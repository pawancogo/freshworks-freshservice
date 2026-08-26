# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/status_page/service_components/common_helper'

RSpec.describe StatusPage::ServiceComponents::Changes::ChangesController, type: :controller, v2_controller: true do
  routes { StatusPage::Engine.routes }

  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper
  include Itil::ChangeHelper
  include ApiV2Helper
  include StatusPage::ConfigsHelper
  include StatusPage::RequestHelper
  include StatusPage::ServiceComponents::CommonHelper

  before do
    setup
    stub_public_api
  end

  let(:change) { create_change }

  before do
    @account.features.status_page.create
    @account.features.service_awareness.create
    @account.reload
  end

  after do
    @account.features.status_page.destroy!
    @account.features.service_awareness.destroy!
  end

  describe 'concern inclusion' do
    it 'includes StatusPage::ChangeLoadable' do
      expect(controller.class.included_modules).to include(StatusPage::ChangeLoadable)
    end

    it 'includes StatusPage::ServiceComponents::ChangePublishableServiceValidator' do
      expect(controller.class.included_modules).to include(StatusPage::ServiceComponents::ChangePublishableServiceValidator)
    end

    it 'inherits from StatusPage::ServiceComponents::ServicesController' do
      expect(controller.class.superclass).to eq(StatusPage::ServiceComponents::ServicesController)
    end
  end

  describe '#publishable_services' do
    let(:status_page_config) { save_single_status_page_config.config }
    let(:status_page_response) { { service_components: { ids: [1, 2] } } }

    context 'invalid scenarios' do
      context 'when change_id is invalid' do
        it 'should return 404' do
          get :publishable_services, construct_params({ change_id: Faker::Number.number(digits: 8), status_page_id: status_page_config[:status_pages].first[:id] })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        it 'should return 403' do
          @account.features.status_page.destroy!
          get :publishable_services, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8) })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_config is absent for current workspace' do
        it 'should return 404' do
          get :publishable_services, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8) })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page_id is not present in status_page_config' do
        before { save_single_status_page_config }

        it 'should return 404' do
          get :publishable_services, construct_params({ change_id: change.display_id, status_page_id: Faker::Number.number(digits: 8) })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when change is deleted' do
        let(:change) { create_change }

        it 'returns bad request' do
          change.update(deleted: true)
          get :publishable_services, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id] })
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response).to eq({ 'code' => 'Bad Request', 'message' => 'Cannot retrieve publishable services from deleted change' })
        end
      end

    end

    context 'valid scenarios' do
      before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: status_page_response.to_json, code: 200)) }

      shared_context 'valid publishable_services cases' do
        before do
          change
          change.workspace.make_current
        end

        context 'with valid change' do
          it 'should return successful response' do
            get :publishable_services, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id] })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'with valid change from non-default workspace' do
          let(:non_default_workspace) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] }) }
          let(:change) { create_change(workspace_id: non_default_workspace.display_id) }
          let(:user_with_view_changes) do
            test_role = create_role(privilege_list: %w[view_changes])
            ws_info = {
              workspace_info: [
                { workspace_id: non_default_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            add_test_esm_agent(@account, ws_info)
          end

          before do
            non_default_workspace
            change
            login_as(user_with_view_changes)
            change.workspace.make_current
          end

          it 'should return successful response' do
            get :publishable_services, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id] })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when proxy service returns error' do
          before do
            config_items = [
              OpenStruct.new(display_id: 1),
              OpenStruct.new(display_id: 2),
              OpenStruct.new(display_id: 3)
            ]
            allow(controller).to receive(:service_component_identifiers).and_return(config_items.pluck(:display_id))
            allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(
              double('Response', body: { error: 'Service Unavailable' }.to_json, code: 503)
            )
          end
          it 'should return the response' do
            get :publishable_services, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id] })
            expect(response).to have_http_status(:service_unavailable)
            expect(parsed_response).to eq({ 'error' => 'Service Unavailable' })
          end
        end
      end

      context 'for public api' do
        include_context 'valid publishable_services cases'
      end
    end

    describe 'privileges' do

      context 'invalid scenarios' do
        context 'when user does not have view_changes privilege' do
          it 'should return 403' do
            test_role = create_role(privilege_list: %w[manage_tickets])
            ws_info = {
              workspace_info: [
                { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :publishable_services, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id] })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when agent has view_changes privilege but not in the workspace of the change' do
          let(:new_it_ws) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] }) }

          # Creating change before creating new workspace as new workspace creation makes it as current and will be used as change workspace.
          before { change }
          it 'should return 403' do
            test_role = create_role(privilege_list: %w[view_changes])
            ws_info = {
              workspace_info: [
                { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :publishable_services, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id] })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when change is assigned to a group' do
          context 'when agent has view_changes with group scope' do
            context 'when agent is not part of the group' do
              let(:group1) { create_group(@account, workspace_id: Workspace.primary_workspace) }
              let!(:change) { create_change({ group_id: group1.id }) }

              it 'should return 403' do
                test_role = create_role(privilege_list: %w[view_changes])
                group = create_group(@account, workspace_id: change.workspace.display_id)
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                get :publishable_services, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id] })
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end

        context 'when change is assigned to an agent' do
          context 'when agent has view_changes with assigned scope' do
            context 'when change is not assigned to the logged in agent' do
              let(:agent) { add_test_esm_agent(@account) }
              let(:change) { create_change({ owner_id: agent.id }) }

              it 'should return 403' do
                test_role = create_role(privilege_list: %w[view_changes])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'], role_type: 2 }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                login_as(user)
                get :publishable_services, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id] })
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end
      end

      context 'valid scenarios' do
        before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: status_page_response.to_json, code: 200)) }

        context 'when user has view_changes privilege' do
          it 'should return 200' do
            test_role = create_role(privilege_list: %w[view_changes])
            ws_info = {
              workspace_info: [
                { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :publishable_services, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id] })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when change is assigned to an agent' do
          context 'when user has view_changes privilege with assigned scope' do
            context 'when change is assigned to the logged in agent' do
              it 'should return 200' do
                test_role = create_role(privilege_list: %w[view_changes])
                ws_info = {
                  workspace_info: [
                    { workspace_id: change.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
                  ]
                }
                user = add_test_esm_agent(@account, ws_info)
                change.update(owner_id: user.id)
                login_as(user)
                get :publishable_services, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id] })
                expect(response).to have_http_status(:ok)
              end
            end
          end
        end
      end
    end

  end

  describe '#service_component_identifiers' do
    let(:controller_instance) { described_class.new }

    it 'should return config service item from change' do
      mock_change = double('change')
      config_items = [
        OpenStruct.new(display_id: 1),
        OpenStruct.new(display_id: 2),
        OpenStruct.new(display_id: 3)
      ]
      allow(mock_change).to receive(:config_service_items).and_return(config_items)
      controller_instance.instance_variable_set(:@change, mock_change)

      result = controller_instance.send(:service_component_identifiers)
      expect(result).to eq([1, 2, 3])
    end

    it 'should return empty array when change has no config service items' do
      mock_change = double('change')
      allow(mock_change).to receive(:config_service_items).and_return([])
      controller_instance.instance_variable_set(:@change, mock_change)

      result = controller_instance.send(:service_component_identifiers)
      expect(result).to eq([])
    end
  end

  describe '#pubishable_itam_services' do
    let(:status_page_config) { save_single_status_page_config.config }
    let!(:services) { (10..99).to_a.sample(5) }
    let!(:publishable_services_response) { generate_publishable_services_response(services).to_json }

    before do
      @account.enable_itam_powered_from_device42!
    end

    after do
      @account.clear_itam_powered_from_device42!
    end

    context 'with valid publishable_itam_services request' do

      before do
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: publishable_services_response, code: 200))
        services.each do |id|
          change.cmdb_requests.new(item_id: id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser]).save!
        end
      end

      it 'should call proxy service and return success' do
        get :publishable_itam_services, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id] })
        expect(response.status).to be(200)
        expect(parsed_response).to eq(JSON.parse(publishable_services_response))
      end
    end

    context 'when there is no impacted services associated' do

      before do
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: { service_components: [] } , code: 200))
      end

      it 'should not call the proxy service' do
          get :publishable_itam_services, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id] })
        expect(response.code.to_i).to be(200)
        expect(parsed_response).to eq({ 'service_components' => [] })
      end
    end

    context 'when proxy service returns error' do
      before do
        services = [
          OpenStruct.new(item_id: 1),
          OpenStruct.new(item_id: 2),
          OpenStruct.new(item_id: 3)
        ]
        allow(controller).to receive(:itam_service_component_identifiers).and_return(services.pluck(:item_id))
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(
          double('Response', body: { error: 'Service Unavailable' }.to_json, code: 503)
        )
      end
      it 'should return the response' do
        get :publishable_itam_services, construct_params({ change_id: change.display_id, status_page_id: status_page_config[:status_pages].first[:id] })
        expect(response).to have_http_status(:service_unavailable)
        expect(parsed_response).to eq({ 'error' => 'Service Unavailable' })
      end
    end
  end
end
