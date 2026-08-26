# frozen_string_literal: true

require_relative '../../spec_helper'
module Asset
  RSpec.describe AssignmentHistoriesController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }

    include Cmdb::CmdbTestHelper
    include Asset::AssignmentHistoryHelper

    describe '#assignment_history' do
      before(:each) do
        setup
        log_in(@agent)
      end

      def check_response(method_name, private_api = false)
        response_body = JSON.parse(response.body)
        expected_response = public_send(method_name, @assignment_history, private_api)
        expect(response_body).to(eq(expected_response))
      end

      contexts = {
        'when asset assignment history created by user' => false,
        'when asset assignment history created by other discovery source' => true
      }

      contexts.each do |context_name, from_discovery|
        context context_name do
          before(:each) do
            RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::PROBE_AUTHOR] if from_discovery
            @config_item = create_config_item({user_id: @agent.id})
            @assignment_history = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: @config_item.id, user_id: @agent.id)
          end

          context 'public API' do
            it 'returns a successful response for assets' do
              get :assignment_history, params: { module_name: 'assets', module_id: @config_item.display_id }, format: :json
              expect(assigns(:asset_id)).to eq(@config_item.id)
              check_response('asset_assignment_history_pattern')
            end

            it 'returns access denied response for assets without view_ci previlage' do
              allow_any_instance_of(User).to receive(:privilege?).with(:view_ci, @config_item, options: ({ workspace_id: @config_item.workspace_id})).and_return(false)
              get :assignment_history, params: { module_name: 'assets', module_id: @config_item.display_id }, format: :json
              assert_response(403)
              match_json(request_error_pattern(:access_denied))
            end

            it 'returns a successful response for users' do
              get :assignment_history, params: { module_name: 'users', module_id: @agent.id }, format: :json
              expect(assigns(:user_id)).to eq(@agent.id)
              check_response('user_assignment_history_pattern')
            end

            it 'returns access denied response for agents without view_agents privilege' do
              expect(@agent.agent?).to be_truthy
              allow_any_instance_of(User).to receive(:privilege?).with(:view_agents).and_return(false)
              get :assignment_history, params: { module_name: 'users', module_id: @agent.id }, format: :json
              expect(assigns(:user_id)).to eq(@agent.id)
              assert_response(403)
              match_json(request_error_pattern(:access_denied))
            end

            it 'returns access denied response for customers/requesters without view_contacts privilege' do
              requester = add_new_user(@account)
              expect(requester.customer?).to be_truthy
              allow_any_instance_of(User).to receive(:privilege?).with(:view_contacts).and_return(false)
              get :assignment_history, params: { module_name: 'users', module_id: requester.id }, format: :json
              expect(assigns(:user_id)).to eq(requester.id)
              assert_response(403)
              match_json(request_error_pattern(:access_denied))
            end

            it 'returns a successful response for customers/requesters with view_contacts privilege' do
              requester = add_new_user(@account)
              expect(requester.customer?).to be_truthy
              get :assignment_history, params: { module_name: 'users', module_id: requester.id }, format: :json
              expect(assigns(:user_id)).to eq(requester.id)
              assert_response(200)
            end
          end

          context 'private API' do
            before(:each) do
              allow(Current).to receive(:private_api?).and_return(true)
              @config_item.update(user_id: nil)
            end

            it 'returns a successful response for assets' do
              get :assignment_history, params: { module_name: 'assets', module_id: @config_item.display_id }, format: :json
              expect(assigns(:asset_id)).to eq(@config_item.id)
              check_response('asset_assignment_history_pattern', true)
            end

            it 'returns access denied response for assets without view_ci previlage' do
              allow_any_instance_of(User).to receive(:privilege?).with(:view_ci, @config_item, options: ({ workspace_id: @config_item.workspace_id})).and_return(false)
              get :assignment_history, params: { module_name: 'assets', module_id: @config_item.display_id }, format: :json
              assert_response(403)
              match_json(request_error_pattern(:access_denied))
            end

            it 'returns a successful response for users' do
              get :assignment_history, params: { module_name: 'users', module_id: @agent.id }, format: :json
              expect(assigns(:user_id)).to eq(@agent.id)
              check_response('user_assignment_history_pattern', true)
            end

            it 'returns access denied response for agents without view_agents privilege' do
              expect(@agent.agent?).to be_truthy
              allow_any_instance_of(User).to receive(:privilege?).with(:view_agents).and_return(false)
              get :assignment_history, params: { module_name: 'users', module_id: @agent.id }, format: :json
              expect(assigns(:user_id)).to eq(@agent.id)
              assert_response(403)
              match_json(request_error_pattern(:access_denied))
            end

            it 'returns access denied response for customers/requesters without view_contacts privilege' do
              requester = add_new_user(@account)
              allow_any_instance_of(User).to receive(:privilege?).with(:view_contacts).and_return(false)
              get :assignment_history, params: { module_name: 'users', module_id: requester.id }, format: :json
              expect(assigns(:user_id)).to eq(requester.id)
              assert_response(403)
              match_json(request_error_pattern(:access_denied))
            end

            it 'returns a successful response for customers/requesters with view_contacts privilege' do
              requester = add_new_user(@account)
              expect(requester.customer?).to be_truthy
              get :assignment_history, params: { module_name: 'users', module_id: requester.id }, format: :json
              expect(assigns(:user_id)).to eq(requester.id)
              assert_response(200)
            end
          end
        end
      end

      context 'when asset assignment history does not exist' do
        it 'returns a bad request response for non-existent assets' do
          non_existent_id = Cmdb::ConfigItem.maximum(:display_id).to_i + 1
          get :assignment_history, params: { module_name: 'assets', module_id: non_existent_id }, format: :json
          expect(response).to have_http_status(:bad_request)
        end

        it 'returns a bad request response for non-existent users' do
          non_existent_id = Agent.maximum(:user_id).to_i + 100000
          get :assignment_history, params: { module_name: 'users', module_id: non_existent_id }, format: :json
          expect(response).to have_http_status(:bad_request)
        end
      end

      context 'when private API and users module' do
        it 'returns assignment list for users' do
          @config_item = create_config_item({user_id: @agent.id})
          @config_item.update(user_id: nil)
          allow(Current).to receive(:private_api?).and_return(true)
          get :assignment_history, params: { module_name: 'users', module_id: @agent.id }, format: :json
          expect(assigns(:user_id)).to eq(@agent.id)
          response_body = JSON.parse(response.body)
          expect(response_body).to include('assignment_history')
          assignment_history = response_body['assignment_history']
          expect(assignment_history).not_to be_empty
          expect(assignment_history[0]['assigned_till']).not_to be_nil
          expect(assignment_history[0]['assigned_by']).not_to be_nil
        end
      end
    end
  end
end
