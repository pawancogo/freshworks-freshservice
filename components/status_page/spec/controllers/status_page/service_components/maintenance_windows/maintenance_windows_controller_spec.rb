# frozen_string_literal: true

require_relative '../../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')

RSpec.describe StatusPage::ServiceComponents::MaintenanceWindows::MaintenanceWindowsController, type: :controller, v2_controller: true do
  routes { StatusPage::Engine.routes }

  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper
  include Itil::ItilModuleHelper
  include ApiV2Helper
  include StatusPage::ConfigsHelper
  include StatusPage::RequestHelper
  include Change::ChangeWindowsTestHelper

  before do
    setup
    stub_public_api
  end

  let(:maintenance_window) do
    create_change_window(
      workspace_id: Workspace.primary_workspace_display_id
    )
  end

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
    it 'includes StatusPage::MaintenanceWindowLoadable' do
      expect(controller.class.included_modules).to include(StatusPage::MaintenanceWindowLoadable)
    end

    it 'does not include any validator (validation handled by loader scoping)' do
      validator_modules = controller.class.included_modules.select { |mod| mod.to_s.include?('Validator') }
      expect(validator_modules).to be_empty
    end

    it 'inherits from StatusPage::ServiceComponents::ServicesController' do
      expect(controller.class.superclass).to eq(StatusPage::ServiceComponents::ServicesController)
    end
  end

  describe '#publishable_services' do
    let(:status_page_config) { save_single_status_page_config.config }
    let(:status_page_response) { { service_components: { ids: [1, 2] } } }

    context 'invalid scenarios' do
      context 'when maintenance_window_id is invalid' do
        it 'should return 404' do
          get :publishable_services, construct_params({ maintenance_window_id: Faker::Number.number(digits: 8), status_page_id: status_page_config[:status_pages].first[:id] })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status page feature is not enabled' do
        it 'should return 403' do
          @account.features.status_page.destroy!
          get :publishable_services, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 8) })
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when status_page_config is absent for current workspace' do
        it 'should return 404' do
          get :publishable_services, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 8) })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when status_page_id is not present in status_page_config' do
        before { save_single_status_page_config }

        it 'should return 404' do
          get :publishable_services, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: Faker::Number.number(digits: 8) })
          expect(response).to have_http_status(:not_found)
        end
      end

    end

    context 'valid scenarios' do
      before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: status_page_response.to_json, code: 200)) }

      shared_context 'valid publishable_services cases' do
        context 'with valid maintenance window' do
          it 'should return successful response' do
            get :publishable_services, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id] })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'with valid maintenance window from non-default workspace' do
          let(:non_default_workspace) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] }) }
          let(:maintenance_window) { create_change_window(workspace_id: non_default_workspace.display_id) }
          let(:user_with_manage_change_lifecycle) do
            test_role = create_role(privilege_list: %w[manage_change_lifecycle])
            ws_info = {
              workspace_info: [
                { workspace_id: non_default_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            account_admin_role = @account.roles.find_by(name: 'Account Admin')
            user.user_roles.where(role: account_admin_role).destroy_all if account_admin_role
            user
          end

          before do
            non_default_workspace
            maintenance_window
            login_as(user_with_manage_change_lifecycle)
          end

          it 'should return successful response' do
            get :publishable_services, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id] })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when there is no impacted services associated' do
          it 'should not call the proxy service' do
            expect(StatusPage::ProxyService).not_to receive(:new)
            get :publishable_services, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id] })
            expect(response).to have_http_status(:ok)
            expect(parsed_response).to eq({ 'service_components' => { 'ids' => [] } })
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
            get :publishable_services, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id] })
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
        context 'when user does not have manage_change_lifecycle privilege' do
          it 'should return 403' do
            test_role = create_role(privilege_list: %w[view_tickets])
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            # Explicitly remove Account Admin role that was auto-assigned
            account_admin_role = @account.roles.find_by(name: 'Account Admin')
            user.user_roles.where(role: account_admin_role).destroy_all if account_admin_role
            login_as(user)
            get :publishable_services, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id] })
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when agent has manage_change_lifecycle privilege but not in the workspace of the maintenance window' do
          let(:new_it_ws) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] }) }

          # Creating maintenance window before creating new workspace as new workspace creation makes it as current and will be used as maintenance window workspace.
          before { maintenance_window }
          it 'should return 403' do
            test_role = create_role(privilege_list: %w[manage_change_lifecycle])
            ws_info = {
              workspace_info: [
                { workspace_id: new_it_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :publishable_services, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id] })
            expect(response).to have_http_status(:forbidden)
          end
        end
      end

      context 'valid scenarios' do
        before { allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(double(body: status_page_response.to_json, code: 200)) }

        context 'when user has manage_change_lifecycle privilege' do
          it 'should return 200' do
            test_role = create_role(privilege_list: %w[manage_change_lifecycle])
            ws_info = {
              workspace_info: [
                { workspace_id: maintenance_window.workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)
            get :publishable_services, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id] })
            expect(response).to have_http_status(:ok)
          end
        end
      end
    end
  end

  describe '#service_component_identifiers' do
    let(:controller_instance) { described_class.new }

    it 'should return services from ImpactedServicesFetcher' do
      mock_maintenance_window = double('maintenance_window')
      config_items = [
        OpenStruct.new(display_id: 1),
        OpenStruct.new(display_id: 2),
        OpenStruct.new(display_id: 3)
      ]

      allow(::Change::ChangeWindows::ImpactedServicesFetcher).to receive(:new)
        .with(change_window: mock_maintenance_window)
        .and_return(double('fetcher', call: config_items))
      controller_instance.instance_variable_set(:@maintenance_window, mock_maintenance_window)

      result = controller_instance.send(:service_component_identifiers)
      expect(result).to eq([1, 2, 3])
    end

    it 'should return empty array when fetcher returns nil' do
      mock_maintenance_window = double('maintenance_window')
      allow(::Change::ChangeWindows::ImpactedServicesFetcher).to receive(:new)
        .with(change_window: mock_maintenance_window)
        .and_return(double('fetcher', call: nil))
      controller_instance.instance_variable_set(:@maintenance_window, mock_maintenance_window)

      result = controller_instance.send(:service_component_identifiers)
      expect(result).to eq([])
    end
  end

  describe '#pubishable_itam_services' do
    let(:status_page_config) { save_single_status_page_config.config }
    let!(:services) { (10..99).to_a.sample(5) }

    before do
      @account.enable_itam_powered_from_device42!
    end

    after do
      @account.clear_itam_powered_from_device42!
    end

    context 'with valid publishable_itam_services request' do
      it 'should call proxy service and return success' do
        get :publishable_itam_services, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id] })
        expect(response.status).to be(200)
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
        get :publishable_itam_services, construct_params({ maintenance_window_id: maintenance_window.id, status_page_id: status_page_config[:status_pages].first[:id] })
        expect(response).to have_http_status(:service_unavailable)
        expect(parsed_response).to eq({ 'error' => 'Service Unavailable' })
      end
    end
  end
end
