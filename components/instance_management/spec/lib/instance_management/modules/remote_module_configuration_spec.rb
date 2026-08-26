# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::RemoteModuleConfiguration, type: :helper, instance_management: true do
  include UsersHelper

  before do
    @agent.make_current
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:instance_configurations).and_return({ 'DepartmentConfiguration' => { remote: true } })
  end

  before_all do
    setup_account_and_instance
    setup_config_set_and_items
    setup_instance_service_and_mapping
    configure_instance_for_users
  end

  after(:all) do
    Account.current.clear_er_sandbox_sdk!
  end

  describe '#export_batch' do
    it 'calls export on instance_service' do
      Account.current.global_workspace_from_cache.make_current
      module_handler = create_module_handler
      expect(module_handler.instance_service).to receive(:export).with(build_export_params(module_handler, @config_set_items))
      module_handler.export_batch(@config_set_items)
    end
  end

  describe '#import_batch' do
    it 'calls import on instance_service and process successfully' do
      Account.current.global_workspace_from_cache.make_current
      module_handler = create_module_handler
      expect(module_handler.instance_service).to receive(:import).with(build_import_params(module_handler, processed_sample_data)).and_return({ code: 200, body: sample_import_response })
      import_status_map = module_handler.import_batch(@config_set_items, [sample_import_data])
      expect(import_status_map).to eq({ import_response: { "#{@department.api_name}" => { model_configuration: "Itil::Department", model_namespace: "DepartmentConfiguration", api_name: @department.api_name, status: 1, validation_message: []} }, unresolved_dependencies: {} })
    end

    it 'calls import on instance_service and process failed' do
      Account.current.global_workspace_from_cache.make_current
      module_handler = create_module_handler
      expect(module_handler.instance_service).to receive(:import).with(build_import_params(module_handler, processed_sample_data)).and_return({ code: 400, body: [] })
      import_status_map = module_handler.import_batch(@config_set_items, [sample_import_data])
      expect(import_status_map).to eq({ import_response: { "#{@department.api_name}" => { status: 2 } }, unresolved_dependencies: {} })
    end

    it 'calls import on instance_service and process with unresolved_markers' do
      Account.current.global_workspace_from_cache.make_current
      module_handler = create_module_handler
      allow(module_handler.marker_processor).to receive(:resolve_field_value).and_return(nil)
      expect(module_handler.instance_service).to receive(:import).with(build_import_params(module_handler, unresolved_sample_data)).and_return({ code: 200, body: unresolved_import_response })
      unresolved_dependencies = []
      unresolved_sample_data[:sandbox_data][:api_markers].each do |marker|
        unresolved_dependencies << { workspace_api_name: marker[:workspace_api_name], module_type: marker[:model_config], api_name: marker[:api_name] }
      end
      import_status_map = module_handler.import_batch(@config_set_items, [sample_import_data])
      expect(import_status_map).to eq({ import_response: { "#{@department.api_name}" => { model_configuration: "Itil::Department", model_namespace: "DepartmentConfiguration", api_name: @department.api_name, status: 4, validation_message: []} }, unresolved_dependencies: { "#{@department.api_name}" => unresolved_dependencies } })
    end
  end

  describe '#resolve_api_name' do
    it 'calls resolve_field_to_value on instance_service with correct parameters' do
      module_handler = create_module_handler
      namespace = 'User'
      source_by = 'id'
      source_value = '123'
      field_name = 'api_name'

      expect(module_handler.instance_service).to receive(:resolve_field_to_value).with(namespace, {field_name: "api_name", source_by: "id", source_value: "123"})
      module_handler.resolve_api_name(namespace, source_by, source_value, field_name)
    end

    it 'returns the resolved value from instance_service' do
      module_handler = create_module_handler
      namespace = 'User'
      source_by = 'id'
      source_value = '123'
      field_name = 'api_name'
      resolved_value = 'resolved_api_name'

      allow(module_handler.instance_service).to receive(:resolve_field_to_value).with(namespace, {field_name: "api_name", source_by: "id", source_value: "123"}).and_return(resolved_value)
      result = module_handler.resolve_api_name(namespace, source_by, source_value, field_name)
      expect(result).to eq(resolved_value)
    end
  end

  describe '#internal_url' do
    it 'returns URL with parent_entity_id when URL includes {parent_entity_id} placeholder' do
      Account.current.global_workspace_from_cache.make_current
      module_handler = create_module_handler

      # Create parent instance configuration
      parent_department = Account.current.departments.second
      parent_config = InstanceManagement::InstanceConfiguration.create!(
        entity_id: parent_department.id,
        entity_api_name: parent_department.api_name,
        module_type: 'DepartmentConfiguration',
        workspace_api_name: Account.current.global_workspace_from_cache.api_name,
        entity_type: 'Itil::Department',
        title: parent_department.name,
        visible: true,
        required: true,
        created_by: User.current.id,
        updated_by: User.current.id
      )

      # Create child instance configuration with parent
      child_department = Account.current.departments.first
      InstanceManagement::InstanceConfiguration.create!(
        entity_id: child_department.id,
        entity_api_name: child_department.api_name,
        module_type: 'DepartmentConfiguration',
        workspace_api_name: Account.current.global_workspace_from_cache.api_name,
        entity_type: 'Itil::Department',
        title: child_department.name,
        visible: true,
        required: true,
        parent_entity_api_name: parent_config.entity_api_name,
        parent_ws_api_name: parent_config.workspace_api_name,
        parent_module_type: parent_config.module_type,
        created_by: User.current.id,
        updated_by: User.current.id
      )

      # Update module mapping with URL including parent_entity_id placeholder
      @instance_service_module_mapping.update!(
        module_config_data: {
          global: true,
          has_dependency: true,
          url: '/workspaces/%{workspace_id}/parents/%{parent_entity_id}/entities/%{entity_id}'
        }
      )

      # Create config object
      config = OpenStruct.new(
        workspace_api_name: Account.current.global_workspace_from_cache.api_name,
        module_type: 'DepartmentConfiguration',
        entity_api_name: child_department.api_name
      )

      result = module_handler.internal_url(config)

      expect(result).to eq("/workspaces/#{Account.current.global_workspace_from_cache.display_id}/parents/#{parent_department.id}/entities/#{child_department.id}")
    end

    it 'handles case when child config exists but parent is not present' do
      Account.current.global_workspace_from_cache.make_current
      module_handler = create_module_handler

      # Create child instance configuration WITHOUT parent
      child_department = Account.current.departments.first
      child_config = InstanceManagement::InstanceConfiguration.create!(
        entity_id: child_department.id,
        entity_api_name: child_department.api_name,
        module_type: 'DepartmentConfiguration',
        workspace_api_name: Account.current.global_workspace_from_cache.api_name,
        entity_type: 'Itil::Department',
        title: child_department.name,
        visible: true,
        required: true,
        parent_entity_api_name: nil,
        parent_ws_api_name: nil,
        parent_module_type: nil,
        created_by: User.current.id,
        updated_by: User.current.id
      )

      # Update module mapping with URL including parent_entity_id placeholder
      @instance_service_module_mapping.update!(
        module_config_data: {
          global: true,
          has_dependency: true,
          url: '/workspaces/%{workspace_id}/parents/%{parent_entity_id}/entities/%{entity_id}'
        }
      )
      allow(module_handler).to receive(:find_instance_service_module_mapping).and_return(@instance_service_module_mapping)

      # When parent is nil, parent_entity_id will be nil due to safe navigation operator
      result = module_handler.internal_url(child_config)

      # The URL should still be generated with nil parent_entity_id
      expect(result).to eq("/workspaces/#{Account.current.global_workspace_from_cache.display_id}/parents//entities/#{child_department.id}")
    end

    it 'returns URL without parent_entity_id when URL does not include {parent_entity_id} placeholder' do
      Account.current.global_workspace_from_cache.make_current
      module_handler = create_module_handler

      department = Account.current.departments.first
      InstanceManagement::InstanceConfiguration.create!(
        entity_id: department.id,
        entity_api_name: department.api_name,
        module_type: 'DepartmentConfiguration',
        workspace_api_name: Account.current.global_workspace_from_cache.api_name,
        entity_type: 'Itil::Department',
        title: department.name,
        visible: true,
        required: true,
        created_by: User.current.id,
        updated_by: User.current.id
      )

      @instance_service_module_mapping.update!(
        module_config_data: {
          global: true,
          has_dependency: true,
          url: '/workspaces/%{workspace_id}/entities/%{entity_id}'
        }
      )

      config = OpenStruct.new(
        workspace_api_name: Account.current.global_workspace_from_cache.api_name,
        module_type: 'DepartmentConfiguration',
        entity_api_name: department.api_name
      )

      result = module_handler.internal_url(config)

      expect(result).to eq("/workspaces/#{Account.current.global_workspace_from_cache.display_id}/entities/#{department.id}")
    end

    it 'returns empty string when entity_id is blank' do
      Account.current.global_workspace_from_cache.make_current
      module_handler = create_module_handler

      @instance_service_module_mapping.update!(
        module_config_data: {
          global: true,
          has_dependency: true,
          url: '/workspaces/%{workspace_id}/entities/%{entity_id}'
        }
      )

      config = OpenStruct.new(
        workspace_api_name: Account.current.global_workspace_from_cache.api_name,
        module_type: 'DepartmentConfiguration',
        entity_api_name: 'non_existent_api_name'
      )

      result = module_handler.internal_url(config)

      expect(result).to eq('')
    end

    it 'returns empty string when instance_config is blank' do
      Account.current.global_workspace_from_cache.make_current
      module_handler = create_module_handler

      config = OpenStruct.new(
        workspace_api_name: Account.current.global_workspace_from_cache.api_name,
        module_type: 'NonExistentConfiguration',
        entity_api_name: @department.api_name
      )

      result = module_handler.internal_url(config)

      expect(result).to eq('')
    end

    it 'returns empty string when url is blank in module_config_data' do
      Account.current.global_workspace_from_cache.make_current
      module_handler = create_module_handler

      department = Account.current.departments.first
      InstanceManagement::InstanceConfiguration.create!(
        entity_id: department.id,
        entity_api_name: department.api_name,
        module_type: 'DepartmentConfiguration',
        workspace_api_name: Account.current.global_workspace_from_cache.api_name,
        entity_type: 'Itil::Department',
        title: department.name,
        visible: true,
        required: true,
        created_by: User.current.id,
        updated_by: User.current.id
      )

      @instance_service_module_mapping.update!(
        module_config_data: { global: true, has_dependency: true }
      )

      config = OpenStruct.new(
        workspace_api_name: Account.current.global_workspace_from_cache.api_name,
        module_type: 'DepartmentConfiguration',
        entity_api_name: department.api_name
      )

      result = module_handler.internal_url(config)

      expect(result).to eq('')
    end
  end

  describe '#internal_url2' do
    let(:module_handler) { create_module_handler }
    let(:workspace) { Account.current.global_workspace_from_cache }
    let(:workspace_id) { workspace.display_id }
    let(:department) { @department || Account.current.departments.first || FactoryBot.create(:department, account: Account.current) }
    let(:entity_id) { department.id }
    let(:department_api_name) { department.api_name }

    before do
      workspace.make_current
      allow(module_handler).to receive(:fetch_workspace_id).with(workspace.api_name).and_return(workspace_id)
      allow(InstanceManagement::Utils).to receive(:ws_by_api_name).with(workspace.api_name).and_return(workspace)
      allow(module_handler).to receive(:resolve_from_configuration).with(workspace, 'DepartmentConfiguration', department_api_name).and_return(double(entity_id: entity_id))
      allow(module_handler).to receive(:find_instance_service_module_mapping).with('DepartmentConfiguration').and_return(@instance_service_module_mapping)
    end

    context 'when URL includes {parent_entity_id}' do
      let(:parent_config) do
        FactoryBot.create(
          :instance_configuration,
          account_id: Account.current.id,
          entity_type: 'Itil::Department',
          entity_api_name: 'parent_department',
          module_type: 'DepartmentConfiguration',
          workspace_api_name: workspace.api_name,
          entity_id: 999
        )
      end
      let(:config) do
        FactoryBot.create(
          :instance_configuration,
          account_id: Account.current.id,
          entity_type: 'Itil::Department',
          entity_api_name: department_api_name,
          module_type: 'DepartmentConfiguration',
          workspace_api_name: workspace.api_name,
          entity_id: entity_id,
          parent_entity_api_name: parent_config.entity_api_name,
          parent_ws_api_name: parent_config.workspace_api_name,
          parent_module_type: parent_config.module_type
        )
      end
      let(:url_template) { "/ws/%{workspace_id}/departments/%{entity_id}/edit?parent=%{parent_entity_id}" }

      before do
        existing_data = @instance_service_module_mapping.module_config_data || {}
        @instance_service_module_mapping.update!(module_config_data: existing_data.merge({ url: url_template }))
      end

      it 'fetches parent entity_id when URL includes {parent_entity_id}' do
        # Verify the URL contains the substring {parent_entity_id} (which is checked in the code)
        expect(url_template).to include("{parent_entity_id}")

        # Verify parent config exists and has entity_id
        expect(parent_config).to be_present
        expect(parent_config.entity_id).to eq("999")

        # The code will call find_by to get the config, then call .parent on it
        # This verifies that the parent lookup works correctly
        result = module_handler.internal_url(config)
        expect(result).to eq("/ws/#{workspace_id}/departments/#{entity_id}/edit?parent=999")
      end
    end

    context 'when URL does not include {parent_entity_id}' do
      let(:config) do
        FactoryBot.create(
          :instance_configuration,
          account_id: Account.current.id,
          entity_type: 'Itil::Department',
          entity_api_name: department_api_name,
          module_type: 'DepartmentConfiguration',
          workspace_api_name: workspace.api_name,
          entity_id: entity_id
        )
      end
      let(:url_template) { "/ws/%{workspace_id}/departments/%{entity_id}/edit" }

      before do
        existing_data = @instance_service_module_mapping.module_config_data || {}
        @instance_service_module_mapping.update!(module_config_data: existing_data.merge({ url: url_template }))
      end

      it 'does not fetch parent entity_id when URL does not include {parent_entity_id}' do
        # The URL doesn't include {parent_entity_id}, so parent_entity_id should be nil
        # Verify the result doesn't include parent entity_id
        result = module_handler.internal_url(config)
        expect(result).to eq("/ws/#{workspace_id}/departments/#{entity_id}/edit")
        expect(result).not_to include("parent=")
      end

      it 'interpolates URL with nil parent_entity_id' do
        result = module_handler.internal_url(config)
        expect(result).to eq("/ws/#{workspace_id}/departments/#{entity_id}/edit")
      end
    end

    context 'when URL includes {parent_entity_id} but parent is nil' do
      let(:config) do
        FactoryBot.create(
          :instance_configuration,
          account_id: Account.current.id,
          entity_type: 'Itil::Department',
          entity_api_name: department_api_name,
          module_type: 'DepartmentConfiguration',
          workspace_api_name: workspace.api_name,
          entity_id: entity_id,
          parent_entity_api_name: nil,
          parent_ws_api_name: nil,
          parent_module_type: nil
        )
      end
      let(:url_template) { "/ws/%{workspace_id}/departments/%{entity_id}/edit?parent=%{parent_entity_id}" }

      before do
        existing_data = @instance_service_module_mapping.module_config_data || {}
        @instance_service_module_mapping.update!(module_config_data: existing_data.merge({ url: url_template }))
      end

      it 'handles nil parent gracefully' do
        result = module_handler.internal_url(config)
        expect(result).to eq("/ws/#{workspace_id}/departments/#{entity_id}/edit?parent=")
      end
    end

    context 'when URL includes {parent_entity_id} but find_by returns nil' do
      let(:config) do
        FactoryBot.create(
          :instance_configuration,
          account_id: Account.current.id,
          entity_type: 'Itil::Department',
          entity_api_name: department_api_name,
          module_type: 'DepartmentConfiguration',
          workspace_api_name: workspace.api_name,
          entity_id: entity_id
        )
      end
      let(:url_template) { "/ws/%{workspace_id}/departments/%{entity_id}/edit?parent=%{parent_entity_id}" }

      before do
        existing_data = @instance_service_module_mapping.module_config_data || {}
        @instance_service_module_mapping.update!(module_config_data: existing_data.merge({ url: url_template }))
      end

      it 'handles nil find_by result gracefully' do
        # Mock find_by to return nil to test the safe navigation path
        allow(InstanceManagement::InstanceConfiguration).to receive(:find_by).with(
          entity_api_name: config.entity_api_name,
          workspace_api_name: config.workspace_api_name,
          module_type: config.module_type
        ).and_return(nil)

        result = module_handler.internal_url(config)
        # When find_by returns nil, &.parent short-circuits and parent_entity_id will be nil
        # The URL will have empty parent value
        expect(result).to eq("/ws/#{workspace_id}/departments/#{entity_id}/edit?parent=")
      end
    end
  end

  private

  def setup_account_and_instance
    Account.current.enable_er_sandbox_sdk!
    Account.current.global_workspace_from_cache.make_current
    Account.current.users.first.make_current
    @cloned_instance = Account.current.current_instance || FactoryBot.create(:cloned_instance, cloned_account_id: Faker::Number.number(digits: 4))
  end

  def setup_config_set_and_items
    @config_set = FactoryBot.create(
      :config_set,
      name: Faker::Name.name,
      operation_type: :export_set,
      operation_context: :selective_sync,
      target_account_id: @cloned_instance.cloned_account_id,
      target_instance_id: @cloned_instance.id,
      workspace_id: Account.current.global_workspace_from_cache.display_id
    )
    @department = Account.current.departments.first
    @config_set_items = [
      FactoryBot.create(
        :config_set_item,
        config_set_id: @config_set.id,
        entity_type: 'Itil::Department',
        entity_api_name: @department.api_name,
        module_type: 'DepartmentConfiguration',
        title: @department.name,
        workspace_api_name: Account.current.global_workspace_from_cache.api_name,
      )
    ]
  end

  def setup_instance_service_and_mapping
    @instance_service = InstanceService.find_by(name: 'SampleService') || InstanceService.create!(
      name: 'SampleService', host_url: Faker::Internet.url, verified: true
    )

    module_mapping_args = {
      instance_service_id: @instance_service.id,
      module_name: 'Itil::Department',
      module_config_name: 'DepartmentConfiguration',
      module_config_data: { global: true, has_dependency: true },
      status: 3
    }

    @instance_service_module_mapping = InstanceServiceModuleMapping.find_by(
      module_config_name: 'DepartmentConfiguration'
    ) || InstanceServiceModuleMapping.create!(module_mapping_args)
  end

  def configure_instance_for_users
    Account.current.users.first(2).each do |user|
      instance_config = Account.current.instance_configurations.find_or_initialize_by(find_params(user.api_name))
      instance_config.assign_attributes(configuration_params(user))
      instance_config.created_by ||= config_created_by
      instance_config.updated_at = Time.zone.now
      instance_config.save
    end
  end

  def create_module_handler
    InstanceManagement::Core::ModuleFactory.get_handler('DepartmentConfiguration')
  end

  def build_export_params(module_handler, config_set_items_batch)
    {
      model_namespace: module_handler.instance_service_module_mapping.module_name,
      model_config: module_handler.instance_service_module_mapping.module_config_name,
      find_by: 'api_name',
      records: config_set_items_batch.map(&:entity_api_name)
    }
  end

  def build_import_params(module_handler, sample_data)
    {
      model_namespace: module_handler.instance_service_module_mapping.module_name,
      model_config: module_handler.instance_service_module_mapping.module_config_name,
      records: [sample_data],
      last_retry: nil,
      operation_context: nil
    }
  end

  def sample_import_response
    [
      {
        model_configuration: 'Itil::Department',
        model_namespace: 'DepartmentConfiguration',
        api_name: @department.api_name,
        status: 1,
        validation_message: []
      }.stringify_keys
    ]
  end

  def unresolved_import_response
    [
      {
        model_configuration: 'Itil::Department',
        model_namespace: 'DepartmentConfiguration',
        api_name: @department.api_name,
        status: 4,
        validation_message: []
      }.stringify_keys
    ]
  end

  def processed_sample_data
    processed_data = sample_import_data.dup
    processed_data[:sandbox_data][:api_markers].each do |marker|
      marker[:target_value] = Account.current.users.find_by(id: marker[:source_value]).id.to_s
      marker[:replaced_count] = 2
      marker[:marker_resolved] = true
    end
    processed_data[:model_data][:head_id] = Account.current.users.first.id
    processed_data[:model_data][:prime_user_id] = Account.current.users.second.id
    processed_data[:model_data][:members] = [Account.current.users.first.id, Account.current.users.second.id]
    processed_data
  end

  def unresolved_sample_data
    processed_data = sample_import_data.dup
    processed_data[:sandbox_data][:api_markers].each do |marker|
      marker[:target_value] = nil
      marker[:replaced_count] = 2
      marker[:marker_resolved] = false
    end
    processed_data[:model_data][:head_id] = nil
    processed_data[:model_data][:prime_user_id] = nil
    processed_data[:model_data][:members] = [nil, nil]
    processed_data
  end

  def sample_import_data
    {
      model_data: {
        name: 'Demo department 21',
        description: 'Demo department Description',
        domain_names: 'domain.30.com, domain31.com',
        skip_domain_validation: false,
        head_id: 'api_marker://User^1^',
        prime_user_id: 'api_marker://User^2^',
        members: ['api_marker://User^1^', 'api_marker://User^2^'],
        api_name: @department.api_name
      },
      sandbox_data: {
        api_markers: [
          {
            model_namespace: 'User',
            workspace_id: Account.current.global_workspace_from_cache.display_id,
            model_config: 'UserConfiguration',
            marker_id: 'User^1^',
            source_value: Account.current.users.first.id,
            field_names: %w[head_id members],
            count: 2,
            marker_type: 0,
            workspace_api_name: Account.current.global_workspace_from_cache.api_name,
            api_name: Account.current.users.first.api_name
          },
          {
            model_namespace: 'User',
            workspace_id: Account.current.global_workspace_from_cache.display_id,
            model_config: 'UserConfiguration',
            marker_id: 'User^2^',
            source_value: Account.current.users.second.id,
            field_names: %w[prime_user_id members],
            count: 2,
            marker_type: 0,
            workspace_api_name: Account.current.global_workspace_from_cache.api_name,
            api_name: Account.current.users.second.api_name
          }
        ]
      }
    }
  end

  def find_params(user_api_name)
    {
      entity_api_name: user_api_name,
      module_type: 'UserConfiguration',
      workspace_api_name: Account.current.global_workspace_from_cache.api_name,
      entity_type: 'User'
    }
  end

  def configuration_params(user)
    {
      entity_id: user.id,
      entity_type: 'User',
      title: user.name[0, 255],
      parent_module_type: nil,
      parent_entity_api_name: nil,
      parent_ws_api_name: nil,
      visible: true,
      required: true,
      created_by: User.current.id,
      updated_by: User.current.id,
      created_at: Time.zone.now,
      updated_at: Time.zone.now
    }
  end
end
