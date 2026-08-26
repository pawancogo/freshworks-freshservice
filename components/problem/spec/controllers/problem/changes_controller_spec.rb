# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Problem::ChangesController, type: :controller, v2_controller: true do
  routes { Problem::Engine.routes }

  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include RolesHelper
  include Itil::ModulesAssociationHelper

  before(:each) do
    setup
  end

  def wrap_cname(params)
    { change: params }
  end

  let(:problem) { create_problem }

  let(:change) { create_change }

  let(:user) { add_test_agent(@account) }

  before(:each) do
    stub_private_api
  end

  describe 'index' do
    it 'should list associated change for a problem' do
      chan = change
      prob = problem
      map_itil_records(prob, chan.id, :change, :link)
      get :index, controller_params({ problem_id: prob.display_id, type: 'itil_problems' })
      expected_response = Change::ChangeBlueprint.render_as_json(chan, view: :api_association)
      expect(JSON.parse(response.body)['changes'][0]).to be_eql(expected_response)
    end

    it 'should list empty associated change for a problem' do
      get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems' })
      expect(JSON.parse(response.body)['changes'].length).to be_eql(0)
    end

    it 'should not list associated changes when invalid problem sent' do
      get :index, controller_params({ problem_id: Time.now.to_i, type: 'itil_problems' })
      expect(response).to have_http_status(404)
    end

    context 'privilege' do
      it 'should not list associated changes if user not having view and edit problems access' do
        custom_role_without_problem = create_role({ name: 'restricted problem view and edit role', privilege_list: user.abilities - [:view_problems, :edit_problems] } )
        restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"], privileges: custom_role_without_problem.privileges })
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems' })
        expect(response).to have_http_status(403)
      end

      it 'should list associated change if user having view problems access only' do
        custom_role_without_problem = create_role({ name: 'restricted problem create role', privilege_list: [:view_problems] } )
        restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"], privileges: custom_role_without_problem.privileges })
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
    end
  end

  describe '#list' do
    it 'should not list already associated change and verify change pattern' do
      allow_any_instance_of(Account).to receive(:itil_multi_association_enhancements?).and_return(true)
      @account.itil_changes.destroy_all
      change_one = create_change
      change_two = create_change
      change_three = create_change
      map_itil_records(problem, change_one.id, :change, :link)
      map_itil_records(problem, change_two.id, :change, :link)
      get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems', filter: Itil::ApiItilConstants::LIST })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      result = JSON.parse(response.body)
      expect(result['changes'].length).to be_eql(1)
      expect(result['changes'][0]).to match_json_expression(Change::ChangeBlueprint.render_as_json([change_three], view: :association_list)[0])
    end

    it 'should list tickets and verify meta' do
      @account.itil_changes.destroy_all
      50.times do
        create_change
      end
      get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems', filter: Itil::ApiItilConstants::LIST })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      result = JSON.parse(response.body)
      expect(result['meta']['has_next']).to be_eql(true)
      expect(result['changes'].length).to be_eql(30)
    end

    it 'should fail when if invalid params sent ' do
      get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems', invalid_page: 2 })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_page', :invalid_field,  message: 'Unexpected/invalid field in request')])
    end
  end

  describe '#associate' do
    context '#valid' do

      it 'should associate multiple changes and verify change associations pattern' do
        change_two = create_change
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [change.display_id, change_two.display_id] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expected_result = Change::ChangeBlueprint.render_as_json([change, change_two], view: :api_association, root: :changes).merge(UserBlueprint.render_as_json([change.requester, change_two.requester], view: :summary, root: :requesters))
        expect(JSON.parse(response.body)).to match_json_expression(expected_result)
      end

      it 'should associate multiple changes + already associated changes and verify change associations pattern' do
        change_one = create_change
        map_itil_records(problem, change_one.id, :change, :link)
        change_two = create_change
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [change.display_id, change_one.display_id, change_two.display_id] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expected_result = Change::ChangeBlueprint.render_as_json([change, change_two], view: :api_association, root: :changes).merge(UserBlueprint.render_as_json([change.requester, change_two.requester], view: :summary, root: :requesters))
        expect(JSON.parse(response.body)).to match_json_expression(expected_result)
      end
    end

    context 'invalid' do
      it 'should throw error when already associated changes alone sent' do
        allow_any_instance_of(Account).to receive(:itil_multi_association_enhancements?).and_return(true)
        change_one = create_change
        change_two = create_change
        map_itil_records(problem, change_one.id, :change, :link)
        map_itil_records(problem, change_two.id, :change, :link)
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [change_one.display_id, change_two.display_id] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'Selected change(s) are already associated with this problem', code: :invalid_value)])
      end

      it 'should throw error when invalid problem sent' do
        put :associate, construct_params({ problem_id: Time.now.to_i, type: 'itil_problems' })
        expect(response).to have_http_status(404)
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

      it 'should throw error when valid + invalid changes are sent' do
        invalid_change = Time.now.to_i
        put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [invalid_change, change.display_id] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: "Either you do not have access to following changes or they do not exist: #{invalid_change}", code: :invalid_value)])
      end
    end
  end

  describe '#privilege' do
    before(:each) do
      custom_role_without_problem = create_role({ name: 'restricted problem create role', privilege_list: user.abilities - [:edit_problems] } )
      restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_problem.id}"], privileges: custom_role_without_problem.privileges })
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
    end

    it 'should not associate tickets when user is not having edit problem access' do
      put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' })
      expect(response).to have_http_status(403)
    end

    it 'should not associate tickets when user not having edit problem access' do
      delete :destroy, construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: change.id })
      expect(response).to have_http_status(403)
    end
  end

  describe '#destroy' do
    context '#multiassociation' do

      context '#valid' do
        it 'should detach ticket from a problem' do
          change_one = create_change
          map_itil_records(problem, change_one.id, :change, :link)
          delete :destroy, construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: change_one.display_id })
          expect(response).to have_http_status(204)
          expect(problem.reload.changes_mapping.length).to be_eql(0)
        end
      end

      context '#invalid' do
        it 'should throw error when invalid problems sent' do
          delete :destroy, construct_params({ problem_id: Time.now.to_i, type: 'itil_problems', id: change.display_id })
          expect(response).to have_http_status(404)
        end

        it 'should throw error when associated change not sent to detach' do
          delete :destroy, construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: change.display_id })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('change_display_id', nil, append_msg: 'This change is not associated with this problem.', code: :invalid_value)])
        end

        it 'should throw error when invalid change sent for detach' do
          delete :destroy, construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: Time.now.to_i })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('change_display_id', nil, append_msg: 'Either you do not have access to following change or they do not exist.', code: :invalid_value)])
        end
      end
    end

    # multi association erm flag cleanup
    context '#singlessociation' do
      context '#valid' do
        it 'should detach ticket from a problem' do
          change_one = create_change
          map_itil_records(problem, change_one.id, :change, :link)
          delete :destroy, construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: change_one.display_id })
          expect(response).to have_http_status(204)
          expect(problem.reload.change_id).to be_eql(nil)
        end
      end

      context '#invalid' do
        it 'should throw error when invalid problems sent' do
          delete :destroy, construct_params({ problem_id: Time.now.to_i, type: 'itil_problems', id: change.display_id })
          expect(response).to have_http_status(404)
        end

        it 'should throw error when associated change not sent to detach' do
          delete :destroy, construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: change.display_id })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('change_display_id', nil, append_msg: 'This change is not associated with this problem.', code: :invalid_value)])
        end

        it 'should throw error when invalid change sent for detach' do
          delete :destroy, construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: Time.now.to_i })
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('change_display_id', nil, append_msg: 'Either you do not have access to following change or they do not exist.', code: :invalid_value)])
        end
      end
    end
  end
  describe 'update associated parent entity' do

    it 'should attach change to a problem and update updated_at' do
      change_one = create_change
      problem.updated_at = Time.zone.now - 1.day
      problem.save!
      updated_at = problem.updated_at
      change_two = create_change
      put :associate, construct_params({ problem_id: problem.display_id, type: 'itil_problems' }, { item_ids: [change_one.display_id, change_two.display_id] })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(problem.reload.updated_at).to_not eql(updated_at)
    end

    it 'should detach changer from a problem and update updated_at' do
      change_one = create_change
      map_itil_records(problem, change_one.id, :change, :link)
      problem.updated_at = Time.zone.now - 1.day
      problem.save!
      updated_at = problem.updated_at
      delete :destroy, construct_params({ problem_id: problem.display_id, type: 'itil_problems', id: change_one.display_id })
      expect(response).to have_http_status(204)
      expect(problem.reload.change_id).to be_eql(nil)
      expect(problem.reload.updated_at).to_not eql(updated_at)
    end
  end
end
