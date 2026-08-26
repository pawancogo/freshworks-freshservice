# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Change::ProblemsController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }

  include GroupHelper
  include RolesHelper
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include TicketHelper
  include Cmdb::CmdbTestHelper
  include Itil::ItilModuleHelper
  include WorkspacesHelper
  include WorkspaceHelper
  include Itil::ModulesAssociationHelper
  include PushToCentralHelper

  before(:each) do
    setup
  end

  def wrap_cname(params)
    { problem: params }
  end

  let(:problem) { create_problem }

  let(:change) { create_change }

  let(:user) { add_test_agent(@account) }

  before(:each) do
    stub_private_api
  end

  def meta_data(has_next: false)
    { meta: { has_next: has_next } }
  end

  describe '#list' do
    context 'privilege' do
      it 'should not list associated problems if user not having view and edit change access - index' do
        custom_role_without_change = create_role({ name: 'restricted change view and edit role', privilege_list: user.abilities - [:view_changes, :edit_changes] } )
        restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_change.id}"], privileges: custom_role_without_change.privileges })
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes' })
        expect(response).to have_http_status(403)
      end
    end

    context 'problem' do
      it 'should list problem and verify problem pattern' do
        items = []
        30.times do
          items << create_problem
        end
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: Itil::ApiItilConstants::LIST })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['problems'].length).to be_eql(30)
        expect(result).to match_json_expression(Problem::ProblemBlueprint.render_as_json(items, { view: :association_list, root: :problems }).merge(meta_data(has_next: result['meta']['has_next'])))
      end

      it 'should should load associated problems and verify ticket pattern' do
        items = []
        requesters = []
        30.times do
          problem = create_problem
          items << problem
          requesters << problem.requester
          map_itil_records(change, problem.id, :problem, :link)
        end
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['problems'].length).to be_eql(30)
        expect(result).to match_json_expression(Problem::ProblemBlueprint.render_as_json(items, { view: :api_association, root: :problems }).merge(UserBlueprint.render_as_json(requesters, { view: :summary, root: :requesters })).merge(meta_data))
      end

      it 'should fail when if invalid params sent ' do
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', invalid_page: 2, filter: Itil::ApiItilConstants::LIST })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_page', :invalid_field,  message: 'Unexpected/invalid field in request')])
      end

      it 'should fail when if invalid filter params sent ' do
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: 'invalid' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('filter', :"It should be one of these values: 'archived,list'", code: :invalid_value)])
      end

      it 'should fail when if invalid filter per page sent ' do
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: Itil::ApiItilConstants::LIST, per_page: Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT + 1 })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('per_page', :"It should be a Positive Integer less than or equal to #{Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT}", code: :invalid_value)])
      end
    end
  end

  describe '#privilege' do
    before(:each) do
      custom_role_without_change = create_role({ name: 'restricted change create role', privilege_list: user.abilities - [:edit_changes] } )
      restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_change.id}"], privileges: custom_role_without_change.privileges })
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
    end

    it 'should not search problems when user not having edit change access' do
      get :api_search, { params: { q: 'test', type: 'itil_changes', version: '_', format: :json, change_id: change.display_id } }
      expect(response).to have_http_status(403)
    end

    it 'should not associate problems when user not having edit change access' do
      put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' })
      expect(response).to have_http_status(403)
    end

    it 'should not associate problems when user not having edit change access' do
      delete :destroy, construct_params({ change_id: change.display_id, type: 'itil_changes', id: problem.id })
      expect(response).to have_http_status(403)
    end
  end

  describe '#detach' do
    it 'should detach problem from a change' do
      map_itil_records(change, problem.id, :problem, :link)
      delete :destroy, construct_params({ change_id: change.display_id, type: 'itil_changes', id: problem.display_id })
      expect(response).to have_http_status(204)
    end

    context '#invalid' do
      it 'should throw error when invalid change sent' do
        delete :destroy, construct_params({ change_id: Time.now.to_i, type: 'itil_changes', id: problem.display_id })
        expect(response).to have_http_status(404)
      end

      it 'should throw error when associated problem not sent to detach' do
        delete :destroy, construct_params({ change_id: change.display_id, type: 'itil_changes', id: problem.display_id })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('problem_display_id', nil, append_msg: 'This problem is not associated with this change.', code: :invalid_value)])
      end

      it 'should throw error when invalid problem sent for detach' do
        delete :destroy, construct_params({ change_id: change.display_id, type: 'itil_changes', id: Time.now.to_i, module_type: Itil::ApiItilConstants::TICKET_TYPE })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('problem_display_id', nil, append_msg: 'Either you do not have access to following problem or they do not exist.', code: :invalid_value)])
      end
    end
  end

  describe '#api_search' do
    before(:each) do
      test_role = create_role({ name: 'change and problem access role', privilege_list: [:view_changes, :edit_changes, :view_problems, :edit_problems] })
      test_user = add_agent(@account, { role_ids: ["#{test_role.id}"], privileges: test_role.privileges })
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(test_user.single_access_token, 'X')
    end

    it 'should verify problem association pattern' do
      subject = ::Faker::Lorem.words(number: 10).join(' ')
      problem = create_problem(subject: subject)
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([problem])
      get :api_search, controller_params({ q: subject.first(10), type: 'itil_changes', version: '_', format: 'json', change_id: change.display_id })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)).to match_json_expression(Problem::ProblemBlueprint.render_as_json([problem], { view: :api_association, root: :problems }))
    end

    it 'should throw error when invalid params sent' do
      subject = ::Faker::Lorem.words(number: 10).join(' ')
      get :api_search, controller_params({ query: subject.first(10), type: 'itil_changes', version: '_', format: 'json', change_id: change.display_id })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      errors = ::JSON.parse(response.body)['errors']
      expect(errors.map { |e| e['field'] }).to include('query')
    end

    it 'should exclude already associated problems from search results' do
      subject = ::Faker::Lorem.words(number: 10).join(' ')
      associated_problem = create_problem(subject: subject)
      unassociated_problem = create_problem(subject: subject)
      map_itil_records(change, associated_problem.id, :problem, :link)
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([unassociated_problem])
      get :api_search, controller_params({ q: subject.first(10), type: 'itil_changes', version: '_', format: 'json', change_id: change.display_id })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_data = ::JSON.parse(response.body)
      returned_problem_ids = response_data['problems'].map { |p| p['id'] }
      expect(returned_problem_ids).to include(unassociated_problem.display_id)
      expect(returned_problem_ids).not_to include(associated_problem.display_id)
    end

    it 'should return all problems when none are associated' do
      subject = ::Faker::Lorem.words(number: 10).join(' ')
      problem1 = create_problem(subject: subject)
      problem2 = create_problem(subject: subject)
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([problem1, problem2])
      get :api_search, controller_params({ q: subject.first(10), type: 'itil_changes', version: '_', format: 'json', change_id: change.display_id })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_data = ::JSON.parse(response.body)
      returned_problem_ids = response_data['problems'].map { |p| p['id'] }
      expect(returned_problem_ids).to include(problem1.display_id)
      expect(returned_problem_ids).to include(problem2.display_id)
    end

    it 'should handle freshquery present condition in construct_es_params' do
      subject = ::Faker::Lorem.words(number: 10).join(' ')
      problem = create_problem(subject: subject)
      allow_any_instance_of(::Itil::LinkModulesConcern).to receive(:construct_es_params).and_return({search_term: subject.first(10), account_id: 1, request_id: 'test', freshquery: 'existing_permissions_query'})
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([problem])
      get :api_search, controller_params({ q: subject.first(10), type: 'itil_changes', version: '_', format: 'json', change_id: change.display_id })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should handle freshquery absent condition in construct_es_params' do
      subject = ::Faker::Lorem.words(number: 10).join(' ')
      problem = create_problem(subject: subject)
      allow_any_instance_of(Change::ProblemsController).to receive(:get_itil_es_param_for_mod).and_return({})
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([problem])
      get :api_search, controller_params({ q: subject.first(10), type: 'itil_changes', version: '_', format: 'json', change_id: change.display_id })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should handle freshquery nil condition in construct_es_params' do
      subject = ::Faker::Lorem.words(number: 10).join(' ')
      problem = create_problem(subject: subject)
      allow_any_instance_of(Change::ProblemsController).to receive(:get_itil_es_param_for_mod).and_return({ freshquery: nil })
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([problem])
      get :api_search, controller_params({ q: subject.first(10), type: 'itil_changes', version: '_', format: 'json', change_id: change.display_id })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should validate accessible_workspace_ids are received as expected in construct_es_params' do
      create_workspaces({ display_id: 1001, name: 'Test IT Workspace 1', template_type: Workspace::TEMPLATE_TYPE[:it] })
      create_workspaces({ display_id: 1002, name: 'Test IT Workspace 2', template_type: Workspace::TEMPLATE_TYPE[:it] })
      mock_workspaces = [
        double('workspace1', display_id: 1001),
        double('workspace2', display_id: 1002)
      ]
      allow_any_instance_of(User).to receive(:user_workspaces).with(:view_problems).and_return(mock_workspaces)
      expected_es_params = {
        search_term: 'test_search',
        account_id: 1,
        request_id: 'test',
        freshquery: 'workspace_id: 1001,1002 AND (-change_id: 12)'
      }
      allow_any_instance_of(Change::ProblemsController).to receive(:construct_es_params).and_return(expected_es_params)
      subject = ::Faker::Lorem.words(number: 10).join(' ')
      problem = create_problem(subject: subject)
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([problem])
      get :api_search, controller_params({ q: subject.first(10), type: 'itil_changes', version: '_', format: 'json', change_id: change.display_id })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    context 'when parent load object failure' do
      it 'should return 400 when parent change is not found' do
        subject = ::Faker::Lorem.words(number: 10).join(' ')
        get :api_search, { params: { q: subject.first(10), type: 'itil_changes', version: '_', format: :json, change_id: ::Time.now.to_i } }
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should return 400 when change_id parameter is missing' do
        subject = ::Faker::Lorem.words(number: 10).join(' ')
        get :api_search, { params: { q: subject.first(10), type: 'itil_changes', version: '_', format: :json } }
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should return 400 when change_id parameter is nil' do
        subject = ::Faker::Lorem.words(number: 10).join(' ')
        get :api_search, { params: { q: subject.first(10), type: 'itil_changes', version: '_', format: :json, change_id: nil } }
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should return 400 when change_id parameter is empty strings' do
        subject = ::Faker::Lorem.words(number: 10).join(' ')
        get :api_search, { params: { q: subject.first(10), type: 'itil_changes', version: '_', format: :json, change_id: '' } }
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end
    end
  end

  describe '#associate' do
    context 'valid' do
      it 'should associate multiple problems and verify problem associations pattern' do
        problem_two = create_problem
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [problem.display_id, problem_two.display_id] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(Problem::ProblemBlueprint.render_as_json([problem, problem_two], { view: :api_association, root: :problems }).merge(UserBlueprint.render_as_json([problem.requester, problem_two.requester], { view: :summary, root: :requesters })))
      end

      it 'should have same uuid for search and central payloads' do
        problem_two = create_problem
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [problem.display_id, problem_two.display_id] })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          problem_update_search_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('problem_update') }[0]['args'][0]['uuid']
          problem_update_central_payload = central_v2_payload('problem_update')[:payload]
          expect(problem_update_central_payload[:uuid]).to eq(problem_update_search_uuid)
        end
      end

      it 'should associate the problems when one of them is already associated and the other is not associated yet' do
        problem_two = create_problem
        change = create_change
        map_itil_records(change, problem.id, :problem, :link)
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [problem.display_id, problem_two.display_id] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(Problem::ProblemBlueprint.render_as_json([problem_two], { view: :api_association, root: :problems }).merge(UserBlueprint.render_as_json([problem_two.requester], { view: :summary, root: :requesters })))
      end

      context 'with itil multi association feature' do
        it 'should associate multiple problems and verify problem associations pattern' do
          problem_two = create_problem
          put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [problem.display_id, problem_two.display_id] })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to match_json_expression(Problem::ProblemBlueprint.render_as_json([problem, problem_two], { view: :api_association, root: :problems }).merge(UserBlueprint.render_as_json([problem.requester, problem_two.requester], { view: :summary, root: :requesters })))
        end
      end

      context 'when a problem is already linked to another change' do
        it 'still lists the problem as available for association' do
          change2 = create_change
          put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [problem.display_id] })
          original_wrapper = controller.class._wrapper_options
          controller.class.wrap_parameters false
          get :index, controller_params({ change_id: change2.display_id, type: 'itil_changes', filter: Itil::ApiItilConstants::LIST })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          controller.class._wrapper_options = original_wrapper
          expect(JSON.parse(response.body)['problems'].map { |p| p['id'] }).to include(problem.display_id)
        end
      end
    end

    context 'invalid' do
      it 'should throw error when invalid change sent' do
        put :associate, construct_params({ change_id: Time.now.to_i, type: 'itil_changes' })
        expect(response).to have_http_status(404)
      end

      it 'should throw error when all the problems which are passed are already associated' do
        problem_two = create_problem
        change = create_change
        map_itil_records(change, problem_two.id, :problem, :link)
        map_itil_records(change, problem.id, :problem, :link)
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [problem.display_id, problem_two.display_id] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'Selected problem(s) are already associated with this change', code: :invalid_value)])
      end

      it 'should throw error when required params not sent' do
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', :"This field cannot be empty", code: :missing_field)])
      end

      it 'should throw error when required params sent as string' do
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: 'invalid_string' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'The value provided is of type String.It should be of type Array', code: :datatype_mismatch)])
      end

      it 'should throw error when required params sent as integer' do
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: Time.now.to_i })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'The value provided is of type Integer.It should be of type Array', code: :datatype_mismatch)])
      end

      it 'should throw error when required params as invalid and valid problems are sent' do
        invalid_problem = Time.now.to_i
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [invalid_problem, problem.display_id] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: "Either you do not have access to following problems or they do not exist: #{invalid_problem}", code: :invalid_value)])
      end
    end
  end
end
