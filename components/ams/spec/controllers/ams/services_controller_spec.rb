# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::ServicesController, type: :controller, v2_controller: true do
  routes { Ams::Engine.routes }
  include Cmdb::CmdbTestHelper
  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include ControllerTestHelper
  include Ams::AlertsHelper

  setup :activate_authlogic

  before_all do
    @account.make_current
    @global_ws  = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
    @account.features.service_awareness.create
  end

  describe '#services for alerts and integrations' do
    before do
      setup
      common_setup
    end

    def common_setup
      @alert = alert_index_data
    end

    let(:primary_ws) { Workspace.primary_workspace }
    let(:group) { create_group(@account, workspace_id: primary_ws.display_id) }
    let(:new_ws) { create_workspaces }
    let(:config_item) { create_config_item(ci_type_id: Cmdb::CiType.services.id) }
    let(:config_item_id) { config_item.display_id }

    shared_examples 'a service endpoint' do |action|
      context 'when user has privileges' do
        it 'invokes ProxyService and renders the response' do
          allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(@alert)
          test_role = create_role(privilege_list: %w[view_ci])
          current_user_login(test_role)
          get(action, controller_params(id: config_item_id))
          expect(response).to have_http_status(:ok)
        end
      end

      context 'when user does not have privileges' do
        it 'will respond with 403 forbidden' do
          allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(@alert)
          test_role = create_role(privilege_list: %w[view_alerts])
          current_user_login(test_role)
          get(action, controller_params({ id: config_item_id }))
          expect(response).to have_http_status(403)
        end
      end
    end

    describe '#alerts' do
      let(:filter_params) do
        [{ 'value' => [config_item_id], 'condition' => 'asset_id', 'operator' => 'is_in' }].to_json
      end

      it_behaves_like 'a service endpoint', :alerts

      context 'when user has privileges and params with filter' do
        it 'invokes ProxyService and renders the response' do
          allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(@alert)
          test_role = create_role(privilege_list: %w[view_ci])
          current_user_login(test_role)
          get :alerts, controller_params(id: config_item_id, filter: filter_params)
          expect(response).to have_http_status(:ok)
        end
      end
    end

    describe '#integrations' do
      it_behaves_like 'a service endpoint', :integrations
    end
  end

  describe '#index' do
    describe 'Non ESM Cases' do
      let(:config_items) { create_config_item_list(2, {ci_type_id: Cmdb::CiType.services.id}) }

      context 'when user doesnt have proper privilege' do
        shared_examples 'services_index_privileges' do |privilege_list, expected_status|
          it "renders #{expected_status} when user has #{privilege_list} privileges" do
            test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: privilege_list)
            agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
            login_as(agent)
            get :index, construct_params({ ids: config_items.map { |asset| asset.display_id }.join(',') })
            expect(response).to have_http_status(expected_status)
          end
        end

        include_examples 'services_index_privileges', [], :forbidden
      end

      context 'with proper privileges' do
        before do
          @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_alerts])
          ws_info = {
            workspace_info: [
              { workspace_id: @global_ws.display_id, observer_of: [], member_of: [@group.id], roles: [{ role_id: test_role.id, role_type: 2  }] }
            ]
          }
          agent = add_test_esm_agent(@account, ws_info)
          login_as(agent)
        end

        let(:expected_ids) { config_items.map { |asset| asset.display_id } }

        it 'renders error when service asset type is disabled' do
          Cmdb::CiType.services.update!(disabled: true)
          get :index, construct_params({ ids: expected_ids.join(',') })
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq('field' => 'asset_type_id', 'message' => 'Service asset type is disabled', 'code' => 'bad_request')
        ensure
          Cmdb::CiType.services.update!(disabled: false)
        end
      end
    end

    describe 'ESM Cases' do
      let(:config_items) { create_config_item_list(2, {ci_type_id: Cmdb::CiType.services.id}) }
      let(:primary_ws) { Workspace.primary_workspace }
      let(:global_ws) { Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]) }
      let(:group) { create_group(@account, workspace_id: primary_ws.display_id) }
      let(:new_ws) { create_workspaces }

      context 'when service belongs to a particular workspace' do
        let(:config_items) { create_config_item_list(2, {workspace_id: primary_ws.display_id, ci_type_id: Cmdb::CiType.services.id}) }
        let(:expected_ids) { config_items.map { |asset| asset.display_id }.sort }
        before do
          test_role = create_role(privilege_list: %w[view_alerts])
          ws_info = {
            workspace_info: [
              { workspace_id: primary_ws.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id }] }
            ]
          }
          user = add_test_esm_agent(@account, ws_info)
          login_as(user)
        end

        it 'renders error when service asset type is disabled' do
          Cmdb::CiType.services.update!(disabled: true)
          get :index, construct_params({ ids: expected_ids.join(','), include: 'type_fields' })
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq('field' => 'asset_type_id', 'message' => 'Service asset type is disabled', 'code' => 'bad_request')
        ensure
          Cmdb::CiType.services.update!(disabled: false)
        end
      end

      context 'with agents belonging to different workspace than the workspace items were created' do

        it 'should return all the services details with type fields' do
          test_role = create_role(privilege_list: %w[view_ci view_alerts])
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
            expect(expected_ids.include?(service['display_id'])).to be(true)
            expect(service.dig('type_fields', "health_#{Cmdb::CiType.services.id}")).not_to be nil
          end
        end

        it 'should return 200' do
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
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end

  private

  def current_user_login(test_role)
    ws_info = {
            role: test_role.id,
            workspace_info: [
              { workspace_id: new_ws.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, role_type: 2 }] }
            ]
          }
    user = add_test_esm_agent(@account, ws_info)
    login_as(user)
  end
end
