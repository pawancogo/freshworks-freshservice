# frozen_string_literal: true
require_relative('../../spec_helper')

RSpec.describe InstanceManagement::InstanceConfigurationController, type: :controller, instance_management: true do
  routes { InstanceManagement::Engine.routes }
  before { setup }
  let(:account) { Account.current }
  let(:instance_configuration) { FactoryBot.create(:instance_configuration) }
  let(:valid_attributes) { attributes_for(:instance_configuration) }
  let(:invalid_attributes) { attributes_for(:instance_configuration, entity_api_name: nil) }

  before_all do
    Account.current.instance_configurations.destroy_all
  end

  before(:each) do
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow(controller).to receive(:allowed_to_access?).and_return(true)
    Account.current.features.instance_management.create
    Account.current.features.instance_management_enable.create
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_admin_home_order, :ADMIN_HOME_ORDER).and_return(InstanceManagement::Constants.const_get(:ADMIN_HOME_ORDER))
  end

  describe 'GET #index' do
    it 'renders the index view' do
      get :index, format: 'json', params: { workspace_id:  Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      expect(response).to have_http_status(:ok)
    end

    it 'renders the index view and verify sort by title with desc order' do
      get :index, format: 'json', params: { order_by: 'title', order_type: 'desc', workspace_id:  Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      expect(response).to have_http_status(:ok)
    end

    it 'renders the index view and verify sort by title with asc order' do
      get :index, format: 'json', params: { order_by: 'title', order_type: 'asc', workspace_id:  Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      expect(response).to have_http_status(:ok)
    end

    it 'renders the index view with order by and type other than title' do
      get :index, format: 'json', params: { order_by: 'updated_by', order_type: 'asc', workspace_id:  Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'GET #configuration_types' do
    it 'returns configuration_types' do
      get :configuration_types, format: 'json', params: { workspace_id:  Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      expect(response).to have_http_status(:ok)
      parsed_response = JSON.parse(response.body)
      configuration_types = parsed_response['instance_configurations'].map { |element| element['module_type'] }
      expect(configuration_types - InstanceManagement::Constants::CONFIGURATIONS.keys).to eq([])
    end

    it 'returns configuration_types with feature required' do
      # sample for feature requirement, ignore.
      allow_any_instance_of(InstanceManagement::InstanceConfigurationController).to receive(:instance_config_admin_home_order).and_return(['SampleConfiguration'])
      allow_any_instance_of(InstanceManagement::InstanceConfigurationController).to receive(:transform_feature_config).and_return({ 'SampleConfiguration' => { global: true, local: true, reorderable: true, features_required: [:instance_management] } })
      get :configuration_types, format: 'json', params: { workspace_id:  Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      expect(response).to have_http_status(:ok)
      parsed_response = JSON.parse(response.body)
      configuration_types = parsed_response['instance_configurations'].map { |element| element['module_type'] }
      expect(configuration_types - InstanceManagement::Constants::CONFIGURATIONS.keys).to eq(['SampleConfiguration'])
    end

    it 'non business module is visible for migration tools request' do
      allow(controller).to receive(:ws_config_mig_req?).and_return(true)
      allow_any_instance_of(Account).to receive(:ws_configs_migration?).and_return(true)
      allow_any_instance_of(InstanceManagement::InstanceConfigurationController).to receive(:instance_config_admin_home_order).and_return(['SampleConfiguration'])
      allow_any_instance_of(InstanceManagement::InstanceConfigurationController).to receive(:transform_feature_config).and_return({ 'SampleConfiguration' => { global: true, non_bs_template: true, local: true, reorderable: true, features_required: [:instance_management] } })
      allow_any_instance_of(Workspace.current.config_sets.active.class).to receive(:find).with('mock').and_return(create_config_set)
      allow_any_instance_of(Workspace).to receive(:it_like_template?).and_return(true)

      get :configuration_types, format: 'json', params: { workspace_id:  Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_id: 'mock' }

      expect(response).to have_http_status(:ok)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['instance_configurations'].first['visible']).to be(true)
    end

    it 'non business module is not visible for migration tools request' do
      allow(controller).to receive(:ws_config_mig_req?).and_return(true)
      allow_any_instance_of(Account).to receive(:ws_configs_migration?).and_return(true)
      allow_any_instance_of(InstanceManagement::InstanceConfigurationController).to receive(:instance_config_admin_home_order).and_return(['SampleConfiguration'])
      allow_any_instance_of(InstanceManagement::InstanceConfigurationController).to receive(:transform_feature_config).and_return({ 'SampleConfiguration' => { global: true, non_bs_template: true, local: true, reorderable: true, features_required: [:instance_management] } })
      allow_any_instance_of(Workspace.current.config_sets.active.class).to receive(:find).with('mock').and_return(create_config_set)
      allow_any_instance_of(Workspace).to receive(:it_like_template?).and_return(false)

      get :configuration_types, format: 'json', params: { workspace_id:  Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_id: 'mock' }

      expect(response).to have_http_status(:ok)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['instance_configurations'].first['visible']).to be(false)
    end

    def create_config_set
      InstanceManagement::ConfigSet.new(
        status: :completed,
        name: 'Some unique name',
        target_workspace_id: Account.current.workspaces.first.display_id,
        workspace_id: Account.current.workspaces.first.display_id,
      )
    end

    it 'returns configuration with flags_ignored true when flags are not enabled' do
      allow_any_instance_of(InstanceManagement::InstanceConfigurationController).to receive(:instance_config_admin_home_order).and_return(['SampleConfiguration'])
      allow_any_instance_of(InstanceManagement::InstanceConfigurationController).to receive(:transform_feature_config).and_return({ 'SampleConfiguration' => { global: true, local: true, reorderable: true, flags_ignored: [:some_test_flag] } })
      allow(controller).to receive(:flags_ignored?).and_return(true)
      allow(controller).to receive(:ws_config_mig_req?).and_return(true)
      allow_any_instance_of(Account).to receive(:ws_configs_migration?).and_return(true)
      allow_any_instance_of(Workspace.current.config_sets.active.class).to receive(:find).and_return(create_config_set)
      allow_any_instance_of(Workspace).to receive(:it_like_template?).and_return(false)

      get :configuration_types, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_id: '123' }

      expect(response).to have_http_status(:ok)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['instance_configurations'].first).to_not be_nil
    end

    it 'returns configuration with flags_ignored true when flags are enabled' do
      allow_any_instance_of(InstanceManagement::InstanceConfigurationController).to receive(:instance_config_admin_home_order).and_return(['SampleConfiguration'])
      allow_any_instance_of(InstanceManagement::InstanceConfigurationController).to receive(:transform_feature_config).and_return({ 'SampleConfiguration' => { global: true, local: true, reorderable: true, flags_ignored: [:some_test_flag] } })
      allow(controller).to receive(:flags_ignored?).and_return(false)
      allow(controller).to receive(:ws_config_mig_req?).and_return(true)
      allow_any_instance_of(Account).to receive(:ws_configs_migration?).and_return(true)
      allow_any_instance_of(Workspace.current.config_sets.active.class).to receive(:find).and_return(create_config_set)
      allow_any_instance_of(Workspace).to receive(:it_like_template?).and_return(false)

      get :configuration_types, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config_set_id: '123' }

      expect(response).to have_http_status(:ok)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['instance_configurations'].first).to be_nil
    end
  end
end
