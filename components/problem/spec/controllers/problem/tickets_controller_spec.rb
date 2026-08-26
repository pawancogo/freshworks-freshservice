# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Problem::TicketsController, type: :controller, v2_controller: true do
  routes { Problem::Engine.routes }

  include Itil::ProblemHelper
  include GroupHelper
  include RolesHelper
  include Itil::ChangeHelper
  include TicketHelper
  include Cmdb::CmdbTestHelper
  include Itil::ItilModuleHelper
  include WorkspacesHelper
  include WorkspaceHelper
  include Itil::ModulesAssociationHelper

  before(:each) do
    setup
  end

  def wrap_cname(params)
    { ticket: params }
  end

  let(:problem) { create_problem }

  let(:ticket) { create_ticket }

  let(:user) { add_test_agent(@account) }

  before(:each) do
    stub_private_api
  end

  def workspace_info(role)
    {
      workspace_info: [
        { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }
      ]
    }
  end

  def meta_data(has_next: false)
    { meta: { has_next: has_next } }
  end

  describe '#index, #archived' do
    context 'private' do
      it 'should return 200 response with associated ticket - index' do
        ticket = create_ticket(status: 5, requester_id: @agent.id)
        map_itil_records(problem, ticket.id, :ticket, :link)
        get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(problem_ticket_associations_pattern(tickets: [ticket], requesters: [ticket.requester]).merge(meta_data))
      end

      it 'should return 200 response with associated ticket - archived index' do
        ticket = create_ticket(status: 5, requester_id: @agent.id)
        map_itil_records(problem, ticket.id, :ticket, :link)
        allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 } }))
        allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:archive_ticket?).and_return(true))
        Archive::TicketWorker.new.perform(ticket_id: ticket.id)
        get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems', filter: Itil::ApiItilConstants::ARCHIVED })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(problem_ticket_associations_pattern(tickets: [ticket], requesters: [ticket.requester]).merge(meta_data))
      end
    end

    context 'privilege' do
      it 'should not list associated tickets if user not having view and edit problems access - index' do
        custom_role_without_problem = create_role({ name: 'restricted problem view and edit role', privilege_list: user.abilities - [:view_problems, :edit_problems] } )
        restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"], privileges: custom_role_without_problem.privileges })
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems' })
        expect(response).to have_http_status(403)
      end
    end

    it 'should not list associated arhived tickets if feature is not present' do
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(false)
      get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems', filter: Itil::ApiItilConstants::ARCHIVED })
      expect(response).to have_http_status(403)
    end

    it 'should list associated tickets data with pagination verification' do
      tickets = []
      requesters = []
      30.times do
        ticket = create_ticket
        map_itil_records(problem, ticket.id, :ticket, :link)
        tickets << ticket
        requesters << ticket.requester
      end
      10.times do
        ticket = create_ticket
        map_itil_records(problem, ticket.id, :ticket, :link)
      end
      get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems', page: 1 })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)).to match_json_expression(problem_ticket_associations_pattern(tickets: tickets, requesters: requesters).merge(meta_data(has_next: true)))
    end
  end

  describe '#privilege' do
    before(:each) do
      custom_role_without_problem = create_role({ name: 'restricted problem create role', privilege_list: user.abilities - [:edit_problems] } )
      restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"], privileges: custom_role_without_problem.privileges })
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
    end

    it 'should not search tickets when user not having edit problem access' do
      get :api_search, controller_params({})
      expect(response).to have_http_status(403)
    end

    it 'should not associate tickets when user not having edit problem access' do
      put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' })
      expect(response).to have_http_status(403)
    end

    it 'should not associate tickets when user not having edit problem access' do
      delete :destroy, construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: ticket.id })
      expect(response).to have_http_status(403)
    end
  end

  describe '#list' do
    it 'should list tickets and verify ticket pattern' do
      30.times do
        create_ticket
      end
      get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems', filter: Itil::ApiItilConstants::LIST })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      result = JSON.parse(response.body)
      expect(result['tickets'].length).to be_eql(30)
      expect(result['tickets'][0]).to match_json_expression(api_ticket_association_pattern(@account.tickets.find_by(display_id: result['tickets'][0]['id'])))
    end

    it 'should list tickets and verify meta' do
      @account.tickets.destroy_all
      60.times do
        create_ticket
      end
      get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems', page: 2, filter: Itil::ApiItilConstants::LIST })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      result = JSON.parse(response.body)
      expect(result['tickets'].length).to be_eql(30)
    end

    it 'should fail when if invalid params sent ' do
      get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems', invalid_page: 2, filter: Itil::ApiItilConstants::LIST })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_page', :invalid_field,  message: 'Unexpected/invalid field in request')])
    end

    it 'should fail when if invalid filter params sent ' do
      get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems', filter: 'invalid' })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('filter', :"It should be one of these values: 'archived,list'", code: :invalid_value)])
    end

    it 'should fail when if invalid filter per page sent ' do
      get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems', filter: Itil::ApiItilConstants::LIST, per_page: Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT + 1 })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('per_page', :"It should be a Positive Integer less than or equal to #{Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT}", code: :invalid_value)])
    end
  end

  describe '#associate' do
    context 'valid' do
      it 'should associate multiple tickets and verify ticket associations pattern' do
        ticket_two = create_ticket
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [ticket.display_id, ticket_two.display_id] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(problem_ticket_associations_pattern(tickets: [ticket, ticket_two], requesters: [ticket.requester, ticket_two.requester]))
      end

      it 'should associate multiple tickets and verify ticket associations pattern with already associated tickets' do
        ticket_two = create_ticket
        problem = create_problem
        map_itil_records(problem, ticket_two.id, :ticket, :link)
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [ticket.display_id] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(problem_ticket_associations_pattern(tickets: [ticket], requesters: [ticket.requester]))
      end

      it 'should associate the tickets when one of them is already associated and the other is not associated yet' do
        ticket_two = create_ticket
        problem = create_problem
        map_itil_records(problem, ticket_two.id, :ticket, :link)
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [ticket.display_id, ticket_two.display_id] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(problem_ticket_associations_pattern(tickets: [ticket], requesters: [ticket.requester]))
      end

      it 'should associate multiple tickets and verify ticket associations pattern - ESM' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems create_problems edit_problems view_tickets manage_tickets])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
        problem = create_problem({workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})
        ticket = create_ticket({workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [ticket.display_id] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(problem_ticket_associations_pattern(tickets: [ticket], requesters: [ticket.requester]))
      end
    end

    context 'invalid' do
      it 'should throw error when invalid problem sent' do
        put :associate, construct_params({ problem_id: Time.now.to_i, type: 'itil_problems' })
        expect(response).to have_http_status(404)
      end

      it 'should throw error when all the tickets which are passed are already associated' do
        ticket_two = create_ticket
        problem = create_problem
        map_itil_records(problem, ticket_two.id, :ticket, :link)
        map_itil_records(problem, ticket.id, :ticket, :link)
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [ticket.display_id, ticket_two.display_id] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'Selected ticket(s) are already associated with this problem', code: :invalid_value)])
      end

      it 'should throw error when required params not sent' do
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', :"This field cannot be empty", code: :missing_field)])
      end

      it 'should throw error when required params sent as string' do
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: 'invalid_string' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'The value provided is of type String.It should be of type Array', code: :datatype_mismatch)])
      end

      it 'should throw error when required params sent as integer' do
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: Time.now.to_i })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'The value provided is of type Integer.It should be of type Array', code: :datatype_mismatch)])
      end

      it 'should throw error when required params as invalid and valid tickets are sent' do
        invalid_ticket = Time.now.to_i
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [invalid_ticket, ticket.display_id] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: "Either you do not have access to following tickets or they do not exist: #{invalid_ticket}", code: :invalid_value)])
      end
    end

    context 'partial_failure' do
      it 'should return failure count as total count when all the tickets which are passed are already associated' do
        ticket_two = create_ticket
        problem = create_problem
        map_itil_records(problem, ticket_two.id, :ticket, :link)
        map_itil_records(problem, ticket.id, :ticket, :link)
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [ticket.display_id, ticket_two.display_id], handle_partial_failure: true })
        result = JSON.parse(response.body)
        assert_response(207)
        expect(result['total_count']).to(eq(result['failed_count']))
      end

      it 'should return partial failure when some of the tickets which are passed are already associated' do
        ticket_two = create_ticket
        problem = create_problem
        map_itil_records(problem, ticket.id, :ticket, :link)
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [ticket.display_id, ticket_two.display_id], handle_partial_failure: true })
        result = JSON.parse(response.body)
        assert_response(207)
        expect(result['failed_count']).to(eq(1))
        expect(result['success_count']).to(eq(1))
        expect(result['errors'][0]['code']).to(eq('incident_association_exists'))
      end

      it 'should return partial failure for user with restricted scope' do
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems manage_problems create_problems edit_problems view_tickets manage_tickets])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent.single_access_token, 'X')
        ticket_two = create_ticket({responder_id: agent.id})
        problem = create_problem({owner_id: agent.id})
        map_itil_records(problem, ticket.id, :ticket, :link)
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [ticket.display_id, ticket_two.display_id], handle_partial_failure: true })
        result = JSON.parse(response.body)
        assert_response(207)
        expect(result['failed_count']).to(eq(1))
        expect(result['success_count']).to(eq(1))
        expect(result['errors'][0]['code']).to(eq('access_denied'))
      end
    end

  end

  describe '#detach' do
    it 'should detach ticket from a problem' do
      map_itil_records(problem, ticket.id, :ticket, :link)
      delete :destroy, construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: ticket.display_id })
      expect(response).to have_http_status(204)
    end

    context '#invalid' do
      it 'should throw error when invalid problems sent' do
        delete :destroy, construct_params({ problem_id: Time.now.to_i, type: 'itil_problems', id: ticket.display_id })
        expect(response).to have_http_status(404)
      end

      it 'should throw error when associated ticket not sent to detach' do
        delete :destroy, construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: ticket.display_id })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ticket_display_id', nil, append_msg: 'This ticket is not associated with this problem.', code: :invalid_value)])
      end

      it 'should throw error when invalid ticket sent for detach' do
        delete :destroy, construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: Time.now.to_i })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ticket_display_id', nil, append_msg: 'Either you do not have access to following ticket or they do not exist.', code: :invalid_value)])
      end
    end
  end

  describe '#search' do
    it 'should verify ticket association pattern' do
      subject = Faker::Lorem.words(number: 10).join(' ')
      ticket = create_ticket(status: 5, requester_id: @agent.id, subject: subject)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ticket])
      get :api_search, controller_params({ q: subject.first(10) })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['tickets'][0]).to match_json_expression(api_ticket_association_pattern(ticket))
    end

    it 'should verify ticket association pattern with assigned ticket permission' do
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_problems)})
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
      subject = Faker::Lorem.words(number: 10).join(' ')
      ticket = create_ticket(status: 5, requester_id: restricted_agent.id, subject: subject)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ticket])
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      get :api_search, controller_params({ q: subject.first(10) })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['tickets'][0]).to match_json_expression(api_ticket_association_pattern(ticket))
    end

    it 'should verify ticket association pattern with secret group disabled' do
      subject = Faker::Lorem.words(number: 10).join(' ')
      ticket = create_ticket(status: 5, requester_id: @agent.id, subject: subject)
      allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(false)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ticket])
      get :api_search, controller_params({ q: subject.first(10) })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['tickets'][0]).to match_json_expression(api_ticket_association_pattern(ticket))
    end

    it 'should verify ticket association pattern with group permission' do
      role = create_role({ name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_problems), modules_scope: { 'tickets_scope': '1' }})
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
      subject = Faker::Lorem.words(number: 10).join(' ')
      ticket = create_ticket(status: 5, requester_id: restricted_agent.id, subject: subject)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ticket])
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      get :api_search, controller_params({ q: subject.first(10) })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['tickets'][0]).to match_json_expression(api_ticket_association_pattern(ticket))
    end

    it 'should throw error when invalid params sent' do
      subject = Faker::Lorem.words(number: 10).join(' ')
      get :api_search, controller_params({ query: subject.first(10) })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('query', :'Unexpected/invalid field in request', code: :invalid_field)])
    end

    context '#ESM' do
      before do
        allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)

        ci_role = create_role({ privilege_list: [:edit_problems, :view_problems] })
        @accessible_workspace = create_workspaces({template_type: 1})
        ws_info = {
          workspace_info: [
            { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role.id }] }
          ]
        }
        @esm_agent = add_test_esm_agent(@account, ws_info)
      end

      before(:each) do

        allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)

        Account.current.clear_all_ticket_custom_fields
        Workspace.current.clear_all_ticket_custom_fields
        ws = create_workspace(state: Workspace::WORKSPACE_STATE[:archived], primary: false, template_type: :it)
        ws.make_current
        all_ticket_custom_fields_value = Workspace.current.all_ticket_custom_fields.each { |field| field.update(workspace_id: Workspace.current.display_id) }
        allow_any_instance_of(Workspace).to receive(:all_ticket_custom_fields).and_return(all_ticket_custom_fields_value)
      end

      it 'should verify ticket association pattern with esm enabled' do
        subject = Faker::Lorem.words(number: 10).join(' ')
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
        ticket = create_ticket(status: 5, requester_id: @agent.id, subject: subject, workspace_id: Workspace.current.display_id)
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ticket])
        get :api_search, controller_params({ q: subject.first(10) })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['tickets'][0]).to match_json_expression(api_ticket_association_pattern(ticket))
      end

      it 'should verify ticket association pattern esm enabled with freshquery' do
        subject = Faker::Lorem.words(number: 10).join(' ')
        ticket = create_ticket(status: 5, requester_id: @agent.id, subject: subject, workspace_id: Workspace.current.display_id)
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@esm_agent.single_access_token, 'X')
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ticket])
        allow_any_instance_of(Workspace::PermissibleQuery::TicketsGlobalSearch).to receive(:build).and_return("(workspace_id:#{@accessible_workspace.id})")
        get :api_search, controller_params({ q: subject.first(10) })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['tickets'][0]).to match_json_expression(api_ticket_association_pattern(ticket))
      end
    end
  end

  describe 'update associated entity updated_at' do

    it 'should attach ticket to a problem and update updated_at' do
      ticket_two = create_ticket
      problem.updated_at = Time.zone.now - 1.day
      problem.save!
      updated_at = problem.updated_at
      put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [ticket.display_id, ticket_two.display_id] })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(problem.reload.updated_at).to_not eql(updated_at)
    end

    it 'should detach tickets from a problem and update updated_at' do
      map_itil_records(problem, ticket.id, :ticket, :link)
      problem.updated_at = Time.zone.now - 1.day
      problem.save!
      updated_at = problem.updated_at
      delete :destroy, construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: ticket.display_id })
      expect(response).to have_http_status(204)
      expect(problem.reload.change_id).to be_eql(nil)
      expect(problem.reload.updated_at).to_not eql(updated_at)
    end
  end
end
