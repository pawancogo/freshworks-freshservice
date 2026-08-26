# frozen_string_literal: true
require 'spec_helper'

describe Search::V2::SpotlightController, 'Device42 search', type: :controller do
  include GroupHelper
  include RolesHelper
  include TicketHelper
  include Cmdb::CmdbTestHelper
  include WorkspacesHelper
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper
  include Cmdb::ProductHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper

  setup :activate_authlogic

  before_all do
    @account.enable_itam_powered_from_device42!
    new_group = create_group(@account)
    @device42_role = create_role({
      name: Faker::Name.name,
      privilege_list: ['manage_tickets', '0', 'view_ci', 'manage_configuration_settings', '', 'edit_note_own', '0', '0', 'view_admin', 'edit_note_own', '0', '0', 'view_admin'],
      modules_scope: {'tickets_scope' => '0', 'cmdb_scope' => '12'}
    })
    @device42_user = add_agent(@account, {role_ids: [@device42_role.id], active: true, group_id: new_group.id})
  end

  before(:each) do
    login_admin
  end

  describe 'devices' do
    context 'when user has view_ci privilege' do
      it 'should search for devices with results and suggest mode' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        mock_device42_search_handler_with_devices(true)
        get :devices, params: { term: 'test-device', suggest: 'true', format: 'json' }
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response['results']).to be_present
        expect(json_response['results'].size).to eq(3)
        expect(json_response['results'][0]['content']).to include('Test Device 1')
        expect(json_response['results'][2]['result_type']).to eq('view_all')
        expect(json_response['results'][2]['module_url']).to include('/search/config_items?device42_type=devices')
      end

      it 'should search for devices with results and non-suggest mode' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        mock_device42_search_handler_with_devices(false)
        get :devices, params: { term: 'test-device', format: 'json' }
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response['results']).to be_present
        expect(json_response['results'].size).to eq(2)
        expect(json_response['results'][0]['content']).to include('Test Device 1')
      end

      it 'should handle empty device results' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        mock_device42_search_handler_with_empty_results
        get :devices, params: { term: 'nonexistent-device', suggest: 'true', format: 'json' }
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response['results'].size).to eq(0)
      end

      it 'should handle search handler exceptions gracefully' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_raise(StandardError, 'Search service unavailable')
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)
        get :devices, params: { term: 'test-device', format: 'json' }
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response['results']).to be_empty
      end
    end

    context 'when user does not have view_ci privilege' do
      it 'should redirect to all search page' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(false)
        get :devices, params: { term: 'test-device', format: 'json' }
        expect(response).to be_redirect
        expect(response).to redirect_to(all_search_v2_spotlight_index_path)
      end
    end
  end

  describe 'assets' do
    context 'when user has view_ci privilege' do
      it 'should search for assets with results and suggest mode' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        mock_device42_search_handler_with_assets(true)
        get :assets, params: { term: 'test-asset', suggest: 'true', format: 'json' }
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response['results']).to be_present
        expect(json_response['results'].size).to eq(3)
        expect(json_response['results'][0]['content']).to include('Test Asset 1')
        expect(json_response['results'][2]['result_type']).to eq('view_all')
      end

      it 'should handle empty asset results' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        mock_device42_search_handler_with_empty_results
        get :assets, params: { term: 'nonexistent-asset', format: 'json' }
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response['results']).to be_empty
      end
    end

    context 'when user does not have view_ci privilege' do
      it 'should redirect to all search page' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(false)
        get :assets, params: { term: 'test-asset', format: 'json' }
        expect(response).to be_redirect
        expect(response).to redirect_to(all_search_v2_spotlight_index_path)
      end
    end
  end

  describe 'resources' do
    context 'when user has view_ci privilege' do
      it 'should search for resources with results and suggest mode' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        mock_device42_search_handler_with_resources(true)
        get :resources, params: { term: 'test-resource', suggest: 'true', format: 'json' }
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response['results']).to be_present
        expect(json_response['results'].size).to eq(3)
        expect(json_response['results'][0]['content']).to include('Test Resource 1')
        expect(json_response['results'][2]['result_type']).to eq('view_all')
      end

      it 'should handle empty resource results' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        mock_device42_search_handler_with_empty_results
        get :resources, params: { term: 'nonexistent-resource', format: 'json' }
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response['results']).to be_empty
      end
    end

    context 'when user does not have view_ci privilege' do
      it 'should redirect to all search page' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(false)
        get :resources, params: { term: 'test-resource', format: 'json' }
        expect(response).to be_redirect
        expect(response).to redirect_to(all_search_v2_spotlight_index_path)
      end
    end
  end

  describe 'software_models' do
    context 'when user has view_ci privilege' do
      it 'should search for software components with results and suggest mode' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        mock_device42_search_handler_with_software_components(true)
        get :software_models, params: { term: 'test-software', suggest: 'true', format: 'json' }
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response['results']).to be_present
        expect(json_response['results'].size).to eq(3)
        expect(json_response['results'][0]['content']).to include('Test Software 1')
        expect(json_response['results'][2]['result_type']).to eq('view_all')
      end

      it 'should handle empty software component results' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        mock_device42_search_handler_with_empty_results
        get :software_models, params: { term: 'nonexistent-software', format: 'json' }
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response['results']).to be_empty
      end
    end

    context 'when user does not have view_ci privilege' do
      it 'should redirect to all search page' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(false)
        get :software_models, params: { term: 'test-software', format: 'json' }
        expect(response).to be_redirect
        expect(response).to redirect_to(all_search_v2_spotlight_index_path)
      end
    end
  end

  describe 'business_services' do
    context 'when user has view_ci privilege' do
      it 'should search for business services with results and suggest mode' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        mock_device42_search_handler_with_business_services(true)
        get :business_services, params: { term: 'test-service', suggest: 'true', format: 'json' }
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response['results']).to be_present
        expect(json_response['results'].size).to eq(3)
      end
    end

    context 'when user does not have view_ci privilege' do
      it 'should redirect to all search page' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(false)
        get :business_services, params: { term: 'test-service', format: 'json' }
        expect(response).to be_redirect
        expect(response).to redirect_to(all_search_v2_spotlight_index_path)
      end
    end
  end

  describe 'application_groups' do
    context 'when user has view_ci privilege' do
      it 'should search for application groups with results and suggest mode' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        mock_device42_search_handler_with_application_groups(true)
        get :application_groups, params: { term: 'test-group', suggest: 'true', format: 'json' }
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response['results']).to be_present
        expect(json_response['results'].size).to eq(3)
      end
    end

    context 'when user does not have view_ci privilege' do
      it 'should redirect to all search page' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(false)
        get :application_groups, params: { term: 'test-group', format: 'json' }
        expect(response).to be_redirect
        expect(response).to redirect_to(all_search_v2_spotlight_index_path)
      end
    end
  end

  describe 'application_components' do
    context 'when user has view_ci privilege' do
      it 'should search for application components with results and suggest mode' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        mock_device42_search_handler_with_application_components(true)
        get :application_components, params: { term: 'test-component', suggest: 'true', format: 'json' }
        expect(response).to be_successful
        json_response = JSON.parse(response.body)
        expect(json_response['results']).to be_present
        expect(json_response['results'].size).to eq(3)
      end
    end

    context 'when user does not have view_ci privilege' do
      it 'should redirect to all search page' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(false)
        get :application_components, params: { term: 'test-component', format: 'json' }
        expect(response).to be_redirect
        expect(response).to redirect_to(all_search_v2_spotlight_index_path)
      end
    end
  end

  describe '#search_device42 method' do
    before(:each) do
      login_admin
    end

    context 'when config is nil (unknown type)' do
      it 'should redirect when type config is not found' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
        allow(controller).to receive(:redirect_user)
        expect(controller).to receive(:redirect_user).once
        controller.send(:search_device42, 'unknown_type')
      end
    end

    context 'when exception occurs during search' do

      it 'should call handle_rendering unless @no_render is true' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
        allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_raise(StandardError, 'Search failed')
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)
        allow(controller).to receive(:render_page_details)
        expect(controller).to receive(:handle_rendering).once
        controller.instance_variable_set(:@no_render, false)
        controller.send(:search_device42, 'device')
      end

      it 'should not call handle_rendering when @no_render is true' do
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
        allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
        allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_raise(StandardError, 'Search failed')
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)
        allow(controller).to receive(:render_page_details)
        expect(controller).not_to receive(:handle_rendering)
        controller.instance_variable_set(:@no_render, true)
        controller.send(:search_device42, 'device')
      end
    end
  end

  describe '#add_device42_section' do
    before(:each) do
      login_admin
      allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
    end

    context 'when items is blank' do
      it 'should return early without adding results when items is blank' do
        controller.instance_variable_set(:@result_json, { results: [] })
        controller.send(:add_device42_section, 'devices', [])
        result_json = controller.instance_variable_get(:@result_json)
        expect(result_json[:results]).to be_empty
      end

      it 'should return early when items is nil' do
        controller.instance_variable_set(:@result_json, { results: [] })
        controller.send(:add_device42_section, 'devices', nil)
        result_json = controller.instance_variable_get(:@result_json)
        expect(result_json[:results]).to be_empty
      end
    end

    context 'when suggest mode and items exceed size limit' do

      it 'should break processing when index exceeds size limit' do
        controller.instance_variable_set(:@suggest, true)
        controller.instance_variable_set(:@result_json, { results: [] })
        controller.instance_variable_set(:@size, 2)
        controller.instance_variable_set(:@search_key, 'test')
        large_items = [
          { 'device_id' => 1, 'name' => 'Device 1' },
          { 'device_id' => 2, 'name' => 'Device 2' },
          { 'device_id' => 3, 'name' => 'Device 3' },
          { 'device_id' => 4, 'name' => 'Device 4' },
          { 'device_id' => 5, 'name' => 'Device 5' }
        ]
        call_count = 0
        allow(controller).to receive(:device42_device_json) do |_item, _id|
          call_count += 1
          { result_type: 'device', content: "Device content #{call_count}" }
        end
        controller.send(:add_device42_section, 'devices', large_items)
        result_json = controller.instance_variable_get(:@result_json)
        expect(result_json[:results].size).to eq(3)
        expect(call_count).to eq(2)
        result_types = result_json[:results].filter_map { |r| r[:result_type] }
        expect(result_types.count('view_all')).to eq(1)
      end
    end

    context 'when testing different device42 types' do
      it 'should execute case type statement with unknown type to cover else scenario' do
        controller.instance_variable_set(:@suggest, false)
        controller.instance_variable_set(:@result_json, { results: [] })
        unknown_items = [{ 'id' => 1, 'name' => 'Test Item' }]
        allow(controller).to receive(:device42_module_details).with('unknown_type').and_return({ heading: false })
        controller.send(:add_device42_section, 'unknown_type', unknown_items)
        result_json = controller.instance_variable_get(:@result_json)
        expect(result_json[:results].size).to eq(1)
        expect(result_json[:results][0]).to eq({ heading: false })
      end

      it 'should execute case type statement for devices' do
        controller.instance_variable_set(:@suggest, false)
        controller.instance_variable_set(:@result_json, { results: [] })
        device_items = [{ 'device_id' => 1, 'name' => 'Test Device' }]
        allow(controller).to receive(:device42_module_details).with('devices').and_return({ heading: false })
        allow(controller).to receive(:device42_device_json).with(device_items[0], 1).and_return({ result_type: 'device', content: 'Device content' })
        controller.send(:add_device42_section, 'devices', device_items)
        result_json = controller.instance_variable_get(:@result_json)
        expect(result_json[:results].size).to eq(2)
      end

      it 'should handle devices type correctly and call device42_device_json' do
        controller.instance_variable_set(:@suggest, false)
        controller.instance_variable_set(:@result_json, { results: [] })
        device_items = [{ 'device_id' => 1, 'name' => 'Test Device' }]
        allow(controller).to receive(:device42_module_details).with('devices').and_return({ heading: false })
        expect(controller).to receive(:device42_device_json).with(device_items[0], 1).and_return({ result_type: 'device', content: 'Device content' })
        controller.send(:add_device42_section, 'devices', device_items)
        result_json = controller.instance_variable_get(:@result_json)
        expect(result_json[:results].size).to eq(2)
        result_types = result_json[:results].filter_map { |r| r[:result_type] }
        expect(result_types).to include('device')
      end

      it 'should handle resources type correctly and call device42_resource_json' do
        controller.instance_variable_set(:@suggest, false)
        controller.instance_variable_set(:@result_json, { results: [] })
        resource_items = [{ 'id' => 1, 'name' => 'Test Resource' }]
        allow(controller).to receive(:device42_module_details).with('resources').and_return({ heading: false })
        expect(controller).to receive(:device42_resource_json).with(resource_items[0], 1).and_return({ result_type: 'resource', content: 'Resource content' })
        controller.send(:add_device42_section, 'resources', resource_items)
        result_json = controller.instance_variable_get(:@result_json)
        expect(result_json[:results].size).to eq(2)
        result_types = result_json[:results].filter_map { |r| r[:result_type] }
        expect(result_types).to include('resource')
      end

      it 'should handle assets type correctly and call device42_asset_json' do
        controller.instance_variable_set(:@suggest, false)
        controller.instance_variable_set(:@result_json, { results: [] })
        asset_items = [{ 'asset_id' => 1, 'name' => 'Test Asset' }]
        allow(controller).to receive(:device42_module_details).with('assets').and_return({ heading: false })
        expect(controller).to receive(:device42_asset_json).with(asset_items[0], 1).and_return({ result_type: 'asset', content: 'Asset content' })
        controller.send(:add_device42_section, 'assets', asset_items)
        result_json = controller.instance_variable_get(:@result_json)
        expect(result_json[:results].size).to eq(2)
        result_types = result_json[:results].filter_map { |r| r[:result_type] }
        expect(result_types).to include('asset')
      end

      it 'should handle software_models type correctly and call device42_software_component_json' do
        controller.instance_variable_set(:@suggest, false)
        controller.instance_variable_set(:@result_json, { results: [] })
        software_items = [{ 'id' => 1, 'name' => 'Test Software' }]
        allow(controller).to receive(:device42_module_details).with('software_models').and_return({ heading: false })
        expect(controller).to receive(:device42_software_component_json).with(software_items[0], 1).and_return({ result_type: 'software_component', content: 'Software content' })
        controller.send(:add_device42_section, 'software_models', software_items)
        result_json = controller.instance_variable_get(:@result_json)
        expect(result_json[:results].size).to eq(2)
        result_types = result_json[:results].filter_map { |r| r[:result_type] }
        expect(result_types).to include('software_component')
      end

      it 'should handle business_services type correctly and call device42_business_service_json' do
        controller.instance_variable_set(:@suggest, false)
        controller.instance_variable_set(:@result_json, { results: [] })
        service_items = [{ 'businessapp_id' => 1, 'name' => 'Test Service' }]
        allow(controller).to receive(:device42_module_details).with('business_services').and_return({ heading: false })
        expect(controller).to receive(:device42_business_service_json).with(service_items[0], 1).and_return({ result_type: 'business_service', content: 'Service content' })
        controller.send(:add_device42_section, 'business_services', service_items)
        result_json = controller.instance_variable_get(:@result_json)
        expect(result_json[:results].size).to eq(2)
        result_types = result_json[:results].filter_map { |r| r[:result_type] }
        expect(result_types).to include('business_service')
      end

      it 'should handle application_groups type correctly and call device42_application_group_json' do
        controller.instance_variable_set(:@suggest, false)
        controller.instance_variable_set(:@result_json, { results: [] })
        group_items = [{ 'affinity_group_id' => 1, 'name' => 'Test Group' }]
        allow(controller).to receive(:device42_module_details).with('application_groups').and_return({ heading: false })
        expect(controller).to receive(:device42_application_group_json).with(group_items[0], 1).and_return({ result_type: 'application_group', content: 'Group content' })
        controller.send(:add_device42_section, 'application_groups', group_items)
        result_json = controller.instance_variable_get(:@result_json)
        expect(result_json[:results].size).to eq(2)
        result_types = result_json[:results].filter_map { |r| r[:result_type] }
        expect(result_types).to include('application_group')
      end

      it 'should handle application_components type correctly and call device42_application_component_json' do
        controller.instance_variable_set(:@suggest, false)
        controller.instance_variable_set(:@result_json, { results: [] })
        component_items = [{ 'appcomp_id' => 1, 'name' => 'Test Component' }]
        allow(controller).to receive(:device42_module_details).with('application_components').and_return({ heading: false })
        expect(controller).to receive(:device42_application_component_json).with(component_items[0], 1).and_return({ result_type: 'application_component', content: 'Component content' })
        controller.send(:add_device42_section, 'application_components', component_items)
        result_json = controller.instance_variable_get(:@result_json)
        expect(result_json[:results].size).to eq(2)
        result_types = result_json[:results].filter_map { |r| r[:result_type] }
        expect(result_types).to include('application_component')
      end
    end
  end

  describe 'coverage for specific uncovered lines' do
    before(:each) do
      login_admin
    end

    describe 'config_items action additional_check ternary' do
      before(:each) do
        allow(controller).to receive(:privilege?).and_return(false)
        allow(controller).to receive(:privilege?).with(:view_ci).and_return(true)
      end

      context 'when check_device42 is true and itam_powered_from_device42? returns false' do
        it 'should set additional_check to true and proceed with search' do
          Account.current.clear_itam_powered_from_device42!
          expect(controller).to receive(:search).once
          allow(controller).to receive(:handle_rendering)
          get :config_items, params: { term: 'test', suggest: 'true' }, format: :json
          Account.current.enable_itam_powered_from_device42!
        end
      end
    end

    describe 'filter actions - rendering' do
      context 'device_filters action rendering' do
        it 'should render device42_filters device template' do
          stub_device42_filter_apis
          get :device_filters
          expect(response).to render_template('device42_filters')
        end
      end

      context 'asset_filters action rendering' do
        it 'should render device42_filters asset template' do
          stub_device42_filter_apis
          get :asset_filters
          expect(response).to render_template('device42_filters')
        end
      end

      context 'resource_filters action rendering' do
        it 'should render device42_filters resource template' do
          stub_device42_filter_apis
          get :resource_filters
          expect(response).to render_template('device42_filters')
        end
      end

      context 'software_component_filters action rendering' do
        it 'should render device42_filters software template' do
          stub_device42_filter_apis
          get :software_component_filters
          expect(response).to render_template('device42_filters')
        end
      end

      context 'business_service_filters action rendering' do
        it 'should render device42_filters business_service template' do
          stub_device42_filter_apis
          get :business_service_filters
          expect(response).to render_template('device42_filters')
        end
      end

      context 'application_group_filters action rendering' do
        it 'should render device42_filters application_group template' do
          stub_device42_filter_apis
          get :application_group_filters
          expect(response).to render_template('device42_filters')
        end
      end

      context 'application_component_filters action rendering' do
        it 'should render device42_filters application_component template' do
          stub_device42_filter_apis
          get :application_component_filters
          expect(response).to render_template('device42_filters')
        end
      end
    end

    describe 'redis_key method for new device42 types' do
      it 'should return correct redis key for business_services action' do
        allow(controller).to receive(:action_name).and_return('business_services')
        expect(controller.send(:redis_key)).to eq(:search_itam_business_service_filter)
      end

      it 'should return correct redis key for business_service_filters action' do
        allow(controller).to receive(:action_name).and_return('business_service_filters')
        expect(controller.send(:redis_key)).to eq(:search_itam_business_service_filter)
      end

      it 'should return correct redis key for application_groups action' do
        allow(controller).to receive(:action_name).and_return('application_groups')
        expect(controller.send(:redis_key)).to eq(:search_itam_application_group_filter)
      end

      it 'should return correct redis key for application_group_filters action' do
        allow(controller).to receive(:action_name).and_return('application_group_filters')
        expect(controller.send(:redis_key)).to eq(:search_itam_application_group_filter)
      end

      it 'should return correct redis key for application_components action' do
        allow(controller).to receive(:action_name).and_return('application_components')
        expect(controller.send(:redis_key)).to eq(:search_itam_application_component_filter)
      end

      it 'should return correct redis key for application_component_filters action' do
        allow(controller).to receive(:action_name).and_return('application_component_filters')
        expect(controller.send(:redis_key)).to eq(:search_itam_application_component_filter)
      end
    end
  end

  private

  def setup_mock_search_handler(result)
    mock_handler = double('GlobalDevice42SearchHandler')
    allow(mock_handler).to receive(:specific_search).and_return(result)
    allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_return(mock_handler)
  end

  def mock_module_details(type)
    allow(controller).to receive(:device42_module_details).with(type).and_return({
      heading: false,
      result_type: 'module_heading'
    })
  end

  def devices_test_data
    [
      { 'device_id' => 1, 'name' => 'Test Device 1', 'device_type' => 'Server', 'location' => 'Data Center A' },
      { 'device_id' => 2, 'name' => 'Test Device 2', 'device_type' => 'Workstation', 'location' => 'Office B' }
    ]
  end

  def mock_device42_search_handler_with_devices(suggest_mode)
    data = devices_test_data
    setup_mock_search_handler({ 'devices' => data, 'total_entries' => 2 })
    stub_device_json_methods(data)
    mock_module_details('devices') unless suggest_mode
  end

  def stub_device_json_methods(data)
    allow(controller).to receive(:device42_device_json).with(data[0], 1).and_return({
      result_type: 'device', content: 'Test Device 1 (#Device-1)', path: '/device42/devices/1'
    })
    allow(controller).to receive(:device42_device_json).with(data[1], 2).and_return({
      result_type: 'device', content: 'Test Device 2 (#Device-2)', path: '/device42/devices/2'
    })
  end

  def assets_test_data
    [
      { 'asset_id' => 1, 'name' => 'Test Asset 1', 'asset_type' => 'Laptop', 'status' => 'Active' },
      { 'asset_id' => 2, 'name' => 'Test Asset 2', 'asset_type' => 'Monitor', 'status' => 'Active' }
    ]
  end

  def mock_device42_search_handler_with_assets(suggest_mode)
    data = assets_test_data
    setup_mock_search_handler({ 'assets' => data, 'total_entries' => 2 })
    stub_asset_json_methods(data)
    mock_module_details('assets') unless suggest_mode
  end

  def stub_asset_json_methods(data)
    allow(controller).to receive(:device42_asset_json).with(data[0], 1).and_return({
      result_type: 'asset', content: 'Test Asset 1 (#Asset-1)', path: '/device42/assets/1'
    })
    allow(controller).to receive(:device42_asset_json).with(data[1], 2).and_return({
      result_type: 'asset', content: 'Test Asset 2 (#Asset-2)', path: '/device42/assets/2'
    })
  end

  def resources_test_data
    [
      { 'id' => 1, 'name' => 'Test Resource 1', 'resource_type' => 'Virtual Machine', 'status' => 'Running' },
      { 'id' => 2, 'name' => 'Test Resource 2', 'resource_type' => 'Storage', 'status' => 'Available' }
    ]
  end

  def mock_device42_search_handler_with_resources(suggest_mode)
    data = resources_test_data
    setup_mock_search_handler({ 'resources' => data, 'total_entries' => 2 })
    stub_resource_json_methods(data)
    mock_module_details('resources') unless suggest_mode
  end

  def stub_resource_json_methods(data)
    allow(controller).to receive(:device42_resource_json).with(data[0], 1).and_return({
      result_type: 'resource', content: 'Test Resource 1 (#Resource-1)', path: '/device42/resources/1'
    })
    allow(controller).to receive(:device42_resource_json).with(data[1], 2).and_return({
      result_type: 'resource', content: 'Test Resource 2 (#Resource-2)', path: '/device42/resources/2'
    })
  end

  def software_test_data
    [
      { 'id' => 1, 'name' => 'Test Software 1', 'version' => '1.0.0', 'vendor' => 'Test Vendor' },
      { 'id' => 2, 'name' => 'Test Software 2', 'version' => '2.0.0', 'vendor' => 'Test Vendor' }
    ]
  end

  def mock_device42_search_handler_with_software_components(suggest_mode)
    data = software_test_data
    setup_mock_search_handler({ 'softwarecomponents' => data, 'total_entries' => 2 })
    stub_software_json_methods(data)
    mock_module_details('software_models') unless suggest_mode
  end

  def stub_software_json_methods(data)
    allow(controller).to receive(:device42_software_component_json).with(data[0], 1).and_return({
      result_type: 'software_component', content: 'Test Software 1 (#Software-1)', path: '/device42/software/1'
    })
    allow(controller).to receive(:device42_software_component_json).with(data[1], 2).and_return({
      result_type: 'software_component', content: 'Test Software 2 (#Software-2)', path: '/device42/software/2'
    })
  end

  def mock_device42_search_handler_with_empty_results
    mock_search_result = {
      'devices' => [],
      'assets' => [],
      'resources' => [],
      'softwarecomponents' => [],
      'businessservices' => [],
      'applicationgroups' => [],
      'applicationcomponents' => [],
      'total_entries' => 0
    }
    mock_handler = double('GlobalDevice42SearchHandler')
    allow(mock_handler).to receive(:specific_search).and_return(mock_search_result)
    allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_return(mock_handler)
  end

  def mock_device42_search_handler_with_business_services(suggest_mode)
    services_data = [
      { 'id' => 1, 'name' => 'Test Service 1' },
      { 'id' => 2, 'name' => 'Test Service 2' }
    ]
    mock_search_result = { 'businessservices' => services_data, 'total_entries' => 2 }
    mock_handler = double('GlobalDevice42SearchHandler')
    allow(mock_handler).to receive(:specific_search).and_return(mock_search_result)
    allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_return(mock_handler)
    allow(controller).to receive(:device42_business_service_json).and_return({ result_type: 'business_service', content: 'Test Service' })
  end

  def mock_device42_search_handler_with_application_groups(suggest_mode)
    groups_data = [
      { 'id' => 1, 'name' => 'Test Group 1' },
      { 'id' => 2, 'name' => 'Test Group 2' }
    ]
    mock_search_result = { 'applicationgroups' => groups_data, 'total_entries' => 2 }
    mock_handler = double('GlobalDevice42SearchHandler')
    allow(mock_handler).to receive(:specific_search).and_return(mock_search_result)
    allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_return(mock_handler)
    allow(controller).to receive(:device42_application_group_json).and_return({ result_type: 'application_group', content: 'Test Group' })
  end

  def mock_device42_search_handler_with_application_components(suggest_mode)
    components_data = [
      { 'id' => 1, 'name' => 'Test Component 1' },
      { 'id' => 2, 'name' => 'Test Component 2' }
    ]
    mock_search_result = { 'applicationcomponents' => components_data, 'total_entries' => 2 }
    mock_handler = double('GlobalDevice42SearchHandler')
    allow(mock_handler).to receive(:specific_search).and_return(mock_search_result)
    allow(Search::V2::GlobalDevice42SearchHandler).to receive(:new).and_return(mock_handler)
    allow(controller).to receive(:device42_application_component_json).and_return({ result_type: 'application_component', content: 'Test Component' })
  end

  def stub_device42_filter_apis
    endpoint = Itam::ITAM_CONFIG['endpoint']
    stub_request(:get, %r{#{Regexp.escape(endpoint)}/api/channel/itam/.*}).to_return(status: 200, body: '[]', headers: {'Content-Type' => 'application/json'})
  end
end
