# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe StatusPage::ServicesController, type: :controller, v2_controller: true do
  routes { StatusPage::Engine.routes }
  include Cmdb::CmdbTestHelper
  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper

  setup :activate_authlogic

  describe '#index' do
    before do
      @account.features.status_page.create
      @account.features.service_awareness.create
      @account.reload
    end

    after do
      @account.features.status_page.destroy!
      @account.features.service_awareness.destroy!
    end

    describe 'ESM Cases' do
      let(:config_items) { create_config_item_list(2, {ci_type_id: Cmdb::CiType.services.id}) }
      let(:primary_ws) { Workspace.primary_workspace }
      let(:global_ws) { Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]) }
      let(:group) { create_group(@account, workspace_id: primary_ws.display_id) }
      let(:new_ws) { create_workspaces }

      before do
        # Enable multi-workspace mode to allow workspace_id in query_hash
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
      end

      context 'with agents belonging to different workspace than the workspace items were created' do
        it 'should return all the services details with type fields' do
          test_role = create_role(privilege_list: %w[view_ci manage_status_page_configs])
          ws_info = {
            workspace_info: [
              { workspace_id: primary_ws.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id }] }
            ]
          }
          user = add_test_esm_agent(@account, ws_info)
          login_as(user)
          expected_ids = config_items.map { |asset| asset.display_id }.sort
          get :index, construct_params({ ids: expected_ids.join(','), include: 'type_fields' })
          expect(response).to have_http_status(:ok)
          index_response = JSON.parse(response.body)
          index_response['services'].each do |service|
            expect(expected_ids.include?(service['display_id'])).to be_truthy
            expect(service.dig('type_fields', "health_#{Cmdb::CiType.services.id}")).not_to be_nil
          end
        end

        it 'should return 403' do
          test_role = create_role(privilege_list: %w[view_ci])
          ws_info = {
            role: test_role.id,
            workspace_info: [
              { workspace_id: new_ws.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, role_type: 2 }] }
            ]
          }
          user = add_test_esm_agent(@account, ws_info)
          login_as(user)
          get :index, construct_params({ ids: config_items.map { |asset| asset.display_id }.join(','), include: 'type_fields' })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when service belongs to a particular workspace' do
        let(:config_items) { create_config_item_list(2, {workspace_id: primary_ws.display_id, ci_type_id: Cmdb::CiType.services.id}) }
        before do
          test_role = create_role(privilege_list: %w[manage_status_page_configs])
          ws_info = {
            workspace_info: [
              { workspace_id: primary_ws.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id }] }
            ]
          }
          user = add_test_esm_agent(@account, ws_info)
          login_as(user)
        end
        let(:expected_ids) { config_items.map { |asset| asset.display_id }.sort }

        it 'lists the services when user has access to it' do
          allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::Utils.wrap_paginate([config_items.last], 1, 1, 1))
          get :index, controller_params({query_hash: [{'value': [primary_ws.display_id], 'condition': 'workspace_id', 'operator': 'is_in'}].to_json,
            ids: expected_ids.join(','), include: 'type_fields'})
          expect(response).to have_http_status(:ok)
          index_response = JSON.parse(response.body)
          index_response['services'].each do |service|
            expect(expected_ids.include?(service['display_id'])).to be_truthy
          end
        end

        it 'renders error when service asset type is disabled' do
          Cmdb::CiType.services.update!(disabled: true)
          get :index, construct_params({ ids: expected_ids.join(',') })
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq('field' => 'asset_type_id', 'message' => 'Service asset type is disabled', 'code' => 'bad_request')
        ensure
          Cmdb::CiType.services.update!(disabled: false)
        end
      end

      it 'renders forbidden when status page feature is not present' do
        @account.reload.features.status_page.destroy!
        test_role = create_role(privilege_list: %w[view_ci manage_status_page_configs])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_ws.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id }] }
          ]
        }
        user = add_test_esm_agent(@account, ws_info)
        login_as(user)
        expected_ids = config_items.map { |asset| asset.display_id }.sort
        get :index, construct_params({ ids: expected_ids.join(',')})
        expect(response).to have_http_status(:forbidden)
      end

      context 'when agent is a workspace admin' do
        let(:new_ws_config_items) { create_config_item_list(2, {workspace_id: new_ws.display_id, ci_type_id: Cmdb::CiType.services.id}) }
        let(:expected_ids) { config_items.map(&:display_id).sort }

        before do
          test_role = create_role(privilege_list: %w[manage_status_page_configs])
          ws_info = {
            workspace_info: [
              { workspace_id: primary_ws.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id }] }
            ]
          }
          user = add_test_esm_agent(@account, ws_info)
          login_as(user)
        end

        # it should return all the services in the workspace which user has access to when query hash is not provided
        it 'should return all services in the workspace when query hash is not provided' do
          # mock Search::V2::QueryHandler when payload provided is "workspace_id: 2"
          allow(request).to receive(:uuid).and_return('mocked-uuid-1234')
          fresh_query = "(health: 1 OR health: 2) AND workspace_id: #{primary_ws.display_id} AND ( deleted:false AND disabled:false )"
          allow(Search::V2::QueryHandler).to receive(:new).with(hash_including(account_id: Account.current.id, context: 'full_text_search',
                                                                               exact_match: false,
                                                                               es_models: { 'configitem' => { model: 'Cmdb::ConfigItem', associations: [] } },
                                                                               current_page: 1, offset: 0, types: ['configitem'],
                                                                               es_params: { search_term: '', account_id: Account.current.id, request_id: nil,
                                                                                            size: 30, offset: 0, from: 0, sort_by: :display_id, sort_direction: :desc,
                                                                                            freshquery: fresh_query},
                                                                               fallback: true)).and_return(double(query_results: Search::Utils.wrap_paginate(config_items, 1, 1, 1)))
          get :index, construct_params({ page: 1})

          expect(response).to have_http_status(:ok)
          index_response = JSON.parse(response.body)
          index_response['services'].each do |service|
            expect(expected_ids.include?(service['display_id'])).to be_truthy
          end
        end

        it 'should return all services in the particular workspace which is sent in query hash' do
          # mock Search::V2::QueryHandler when payload provided is "workspace_id: 2"
          allow(request).to receive(:uuid).and_return('mocked-uuid-1234')
          # (workspace_id: 2) AND (ci_type_id: 127367,127368,127409,127410,127411,127412,127413,127347) AND ( deleted:false AND disabled:false )
          fresh_query = "(workspace_id: #{primary_ws.display_id}) AND (ci_type_id: #{Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:services] }, true).subtree_ids.join(',')}) AND ( deleted:false AND disabled:false )"
          allow(Search::V2::QueryHandler).to receive(:new).with(hash_including(account_id: Account.current.id, context: 'full_text_search',
                                                                               exact_match: false,
                                                                               es_models: { 'configitem' => { model: 'Cmdb::ConfigItem', associations: [] } },
                                                                               current_page: 1, offset: 0, types: ['configitem'],
                                                                               es_params: { search_term: '', account_id: Account.current.id, request_id: nil,
                                                                                            size: 30, offset: 0, from: 0, sort_by: :display_id, sort_direction: :desc,
                                                                                            freshquery: fresh_query},
                                                                               fallback: true)).and_return(double(query_results: Search::Utils.wrap_paginate(config_items, 1, 1, 1)))
          get :index, construct_params({query_hash: [{'value': [primary_ws.display_id], 'condition': 'workspace_id', 'operator': 'is_in'}].to_json,
                                        page: 1})
          expect(response).to have_http_status(:ok)
          index_response = JSON.parse(response.body)
          index_response['services'].each do |service|
            expect(expected_ids.include?(service['display_id'])).to be_truthy
          end
        end

        it 'should return all services in the accessible workspaces when query hash contains workspace which user does not have permission' do
          # mock Search::V2::QueryHandler when payload provided is "workspace_id: 2"
          allow(request).to receive(:uuid).and_return('mocked-uuid-1234')
          fresh_query = "(ci_type_id: #{Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:services] }, true).subtree_ids.join(',')}) AND workspace_id: #{primary_ws.display_id} AND ( deleted:false AND disabled:false )"
          allow(Search::V2::QueryHandler).to receive(:new).with(hash_including(account_id: Account.current.id, context: 'full_text_search',
                                                                               exact_match: false,
                                                                               es_models: { 'configitem' => { model: 'Cmdb::ConfigItem', associations: [] } },
                                                                               current_page: 1, offset: 0, types: ['configitem'],
                                                                               es_params: { search_term: '', account_id: Account.current.id, request_id: nil,
                                                                                            size: 30, offset: 0, from: 0, sort_by: :display_id, sort_direction: :desc,
                                                                                            freshquery: fresh_query},
                                                                               fallback: true)).and_return(double(query_results: Search::Utils.wrap_paginate(config_items, 1, 1, 1)))
          get :index, construct_params({query_hash: [{'value': [new_ws.display_id], 'condition': 'workspace_id', 'operator': 'is_in'}].to_json,
                                        page: 1})
          expect(response).to have_http_status(:ok)
          index_response = JSON.parse(response.body)
          index_response['services'].each do |service|
            expect(expected_ids.include?(service['display_id'])).to be_truthy
          end
        end

        it 'should return all services in the accessible workspaces when query hash contains workspace which does not exist' do
          # mock Search::V2::QueryHandler when payload provided is "workspace_id: 2"
          allow(request).to receive(:uuid).and_return('mocked-uuid-1234')
          fresh_query = "(ci_type_id: #{Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:services] }, true).subtree_ids.join(',')}) AND workspace_id: #{primary_ws.display_id} AND ( deleted:false AND disabled:false )"
          allow(Search::V2::QueryHandler).to receive(:new).with(hash_including(account_id: Account.current.id, context: 'full_text_search',
                                                                               exact_match: false,
                                                                               es_models: { 'configitem' => { model: 'Cmdb::ConfigItem', associations: [] } },
                                                                               current_page: 1, offset: 0, types: ['configitem'],
                                                                               es_params: { search_term: '', account_id: Account.current.id, request_id: nil,
                                                                                            size: 30, offset: 0, from: 0, sort_by: :display_id, sort_direction: :desc,
                                                                                            freshquery: fresh_query},
                                                                               fallback: true)).and_return(double(query_results: Search::Utils.wrap_paginate(config_items, 1, 1, 1)))
          get :index, construct_params({query_hash: [{'value': [10001], 'condition': 'workspace_id', 'operator': 'is_in'}].to_json,
                                        page: 1})
          expect(response).to have_http_status(:ok)
          index_response = JSON.parse(response.body)
          index_response['services'].each do |service|
            expect(expected_ids.include?(service['display_id'])).to be_truthy
          end
        end

      end
    end
  end
end
