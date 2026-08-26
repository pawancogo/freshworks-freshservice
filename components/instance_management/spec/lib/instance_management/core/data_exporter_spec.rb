# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe InstanceManagement::Core::DataExporter, instance_management: true do
  let(:cloned_instance) { Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' }) }
  before_all do
    @config_set = InstanceManagement::ConfigSet.new(id: 1, account_id: Account.current.id)
  end

  context '#perform' do
    it 'should skip performing if config set is completed' do
      allow(@config_set).to receive(:completed?).and_return(true)
      class_object = described_class.new({ config_set: @config_set, clone_flow: false })
      class_object.perform
      expect(Rails.logger).not_to receive(:info)
      expect(class_object).not_to receive(:export_global_configurations)
    end
    it 'should skip updating index csv file if it is clone flow and remote modules are present' do
      allow(@config_set).to receive(:completed?).and_return(false)
      allow_any_instance_of(described_class).to receive(:export_global_configurations)
      allow_any_instance_of(described_class).to receive(:export_local_configurations)
      expect(Rails.logger).to receive(:info).with('Flag is enabled so index dump will be pushed to S3 via microserviceflow service').exactly(1).times
      expect(Rails.logger).to receive(:info).with("Successfully exported the config set 1").exactly(1).times
      class_object = described_class.new({ config_set: @config_set, clone_flow: true })
      expect(class_object).to receive(:compress_and_store_dump).with(@config_set)
      allow(class_object).to receive(:can_skip_storing_config_set_in_index?).and_return(true)
      class_object.perform
    end
  end

  context '#can_skip_storing_config_set_in_index?' do
    it 'should return true when all conditions are pass' do
      Account.current.enable_er_sandbox_sdk!
      allow(InstanceServiceModuleMapping).to receive(:active_remote_modules).and_return([InstanceServiceModuleMapping.new])
      result = described_class.new({ config_set: @config_set, clone_flow: true }).safe_send(:can_skip_storing_config_set_in_index?)
      expect(result).to eq(true)
      Account.current.clear_er_sandbox_sdk!
    end

    it 'should return false when sandbox sdk flag is not enabled' do
      allow(Account.current).to receive(:er_sandbox_sdk?).and_return(false)
      allow(InstanceServiceModuleMapping).to receive(:active_remote_modules).and_return([InstanceServiceModuleMapping.new])
      result = described_class.new({ config_set: @config_set, clone_flow: true }).safe_send(:can_skip_storing_config_set_in_index?)
      expect(result).to eq(false)
    end

    it 'should return false when it is not clone flow' do
      allow(Account.current).to receive(:er_sandbox_sdk?).and_return(false)
      allow(InstanceServiceModuleMapping).to receive(:active_remote_modules).and_return([InstanceServiceModuleMapping.new])
      result = described_class.new({ config_set: @config_set, clone_flow: false }).safe_send(:can_skip_storing_config_set_in_index?)
      expect(result).to eq(false)
    end

    it 'should return false when remote module is not present' do
      allow(Account.current).to receive(:er_sandbox_sdk?).and_return(false)
      allow(InstanceServiceModuleMapping).to receive(:active_remote_modules).and_return([])
      result = described_class.new({ config_set: @config_set, clone_flow: false }).safe_send(:can_skip_storing_config_set_in_index?)
      expect(result).to eq(false)
    end
  end

  describe 'remote modules are present' do
    before_all do
      Account.current.enable_er_sandbox_sdk!
    end
    after(:all) do
      Account.current.clear_er_sandbox_sdk!
    end
    it 'should call handle_post_export' do
      config_set = FactoryBot.create(:config_set, target_instance_id: cloned_instance.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      data_exporter = described_class.new({ config_set: config_set, clone_flow: false })
      allow(data_exporter).to receive(:export_global_configurations).and_return(true)
      allow(data_exporter).to receive(:export_local_configurations).and_return(true)
      expect(data_exporter).to receive(:handle_post_export).and_call_original
      data_exporter.perform
      expect(config_set.reload.status).to eq('import_initiated')
    end
    it 'should not call handle_post_export' do
      config_set = InstanceManagement::ConfigSet.new(account_id: Account.current.id, source_account_id: @source_account_id, target_account_id: @target_account_id, name: 'sample config_set', workspace_id: 1, operation_type: :export_set, status: :in_progress)
      data_exporter = described_class.new({ config_set: config_set, clone_flow: true })
      allow(data_exporter).to receive(:export_global_configurations).and_return(true)
      allow(data_exporter).to receive(:export_local_configurations).and_return(true)
      allow(InstanceServiceModuleMapping).to receive(:active_remote_modules).and_return([1])
      expect(data_exporter).not_to receive(:handle_post_export)
      expect(Rails.logger).to receive(:info).at_least(:once)
      data_exporter.perform
    end
    it 'should raise error' do
      config_set = FactoryBot.create(:config_set, { workspace_id: Faker::Number.number(digits: 2), target_instance_id: cloned_instance.id })
      data_exporter = described_class.new({ config_set: config_set, clone_flow: false })
      allow(data_exporter).to receive(:export_global_configurations).and_return(true)
      allow(data_exporter).to receive(:export_local_configurations).and_return(true)
      allow(data_exporter).to receive(:handle_post_export).and_raise('error')
      expect(Rails.logger).to receive(:error)
      data_exporter.perform
      expect(config_set.reload.status).to eq('failed')
    end
  end

  describe 'DataExporter' do
    let(:sample_response) { sample_export_response }
    let(:global_config) { { 'DepartmentConfiguration' => { global: true, remote: true }, 'UserConfiguration' => { global: true } } }
    let(:local_config) { { 'AgentGroupConfiguration' => { local: true } } }

    before do
      setup_instance_service_and_mapping
      FactoryBot.create(:instance_service_module_mapping, module_config_name: 'DepartmentConfiguration', module_name: 'Itil::Department')
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:instance_configurations).and_return(global_config)
      allow_any_instance_of(InstanceManagement::InstanceConfigurationHelper).to receive(:filtered_global_module_order).and_return(global_config)
      allow_any_instance_of(InstanceManagement::InstanceConfigurationHelper).to receive(:filtered_local_module_order).and_return(local_config)
      allow_any_instance_of(InstanceManagement::Modules::Utils::MarkerProcessor).to receive(:update_marker_api_names).and_return(true)
    end

    before_all do
      Account.current.enable_er_sandbox_sdk!
    end

    after(:all) do
      Account.current.clear_er_sandbox_sdk!
    end

    context 'when performing export without clone_flow' do
      let(:clone_flow) { false }

      it 'updates status to completed except for unknown configuration' do
        config_set = FactoryBot.create(:config_set, target_instance_id: cloned_instance.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        data_exporter = described_class.new(config_set: config_set, clone_flow: clone_flow)
        allow_any_instance_of(InstanceManagement::Modules::RemoteModuleConfiguration).to receive(:export_batch).and_return(sample_response)
        config_set_items = [
          FactoryBot.create(:config_set_item, config_set: config_set, entity_api_name: 'demo_department', entity_type: 'Itil::Department', status: :not_processed, module_type: 'DepartmentConfiguration'),
          FactoryBot.create(:config_set_item, config_set: config_set, entity_id: Account.current.users.first.id, entity_api_name: Account.current.users.first.api_name, entity_type: 'User', status: :not_processed, module_type: 'UserConfiguration'),
          FactoryBot.create(:config_set_item, config_set: config_set, entity_id: Account.current.groups.last.id, entity_api_name: Account.current.groups.last.api_name, entity_type: 'AgentGroup', status: :not_processed, module_type: 'AgentGroupConfiguration', workspace_api_name: Account.current.workspaces.find_by(display_id: 2).api_name),
          FactoryBot.create(:config_set_item, config_set: config_set, entity_id: 1, entity_api_name: 'demo_unknown', entity_type: 'Unknown', status: :not_processed, module_type: 'UnknownConfiguration', workspace_api_name: Account.current.workspaces.find_by(display_id: 2).api_name)
        ]

        data_exporter.perform

        expect(config_set_items[0].reload.status).to eq('completed')
        expect(config_set_items[1].reload.status).to eq('completed')
        expect(config_set_items[2].reload.status).to eq('system_failed')
        expect(config_set_items[3].reload.status).to eq('not_processed')
      end

      it 'updates status to failed when export fails' do
        fail_config_set = FactoryBot.create(:config_set, target_instance_id: cloned_instance.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        data_exporter = described_class.new(config_set: fail_config_set, clone_flow: clone_flow)
        fail_config_set_item = FactoryBot.create(:config_set_item, config_set: fail_config_set, entity_api_name: 'demo_department', entity_type: 'Itil::Department', status: :not_processed, module_type: 'DepartmentConfiguration', workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name)
        allow_any_instance_of(InstanceManagement::Modules::RemoteModuleConfiguration).to receive(:export_batch).and_return({ code: 400 })
        data_exporter.perform
        expect(fail_config_set_item.reload.status).to eq('system_failed')
      end

      it 'updates status to failed when export success/fail but exception occured' do
        fail_config_set = FactoryBot.create(:config_set, target_instance_id: cloned_instance.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        data_exporter = described_class.new(config_set: fail_config_set, clone_flow: clone_flow)
        fail_config_set_item = FactoryBot.create(:config_set_item, config_set: fail_config_set, entity_api_name: 'demo_department', entity_type: 'Itil::Department', status: :not_processed, module_type: 'DepartmentConfiguration', workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name)
        allow_any_instance_of(InstanceManagement::Modules::RemoteModuleConfiguration).to receive(:export_batch).and_raise('error')
        expect(Rails.logger).to receive(:error).and_call_original
        data_exporter.perform
        expect(fail_config_set_item.reload.status).to eq('system_failed')
      end

      it 'updates status to failed when export success but exception occured during storage' do
        fail_config_set = FactoryBot.create(:config_set, target_instance_id: cloned_instance.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        data_exporter = described_class.new(config_set: fail_config_set, clone_flow: clone_flow)
        fail_config_set_item = FactoryBot.create(:config_set_item, config_set: fail_config_set, entity_api_name: 'demo_department', entity_type: 'Itil::Department', status: :not_processed, module_type: 'DepartmentConfiguration', workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name)
        allow_any_instance_of(InstanceManagement::Modules::RemoteModuleConfiguration).to receive(:export_batch).and_return(sample_response)
        allow_any_instance_of(InstanceManagement::Core::Helpers::StorageHelper).to receive(:store_module_data_local).and_raise('error')
        expect(Rails.logger).to receive(:error).and_call_original
        data_exporter.perform
        expect(fail_config_set_item.reload.status).to eq('system_failed')
      end
    end

    context 'when performing export with clone_flow' do
      let(:clone_flow) { true }
      let(:module_list) { ['DepartmentConfiguration'] }
      let(:config_set) { FactoryBot.create(:config_set, target_instance_id: cloned_instance.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let(:data_exporter) { described_class.new(config_set: config_set, clone_flow: clone_flow) }
      before do
        allow(data_exporter).to receive(:modules_for_export).and_return(module_list)
        allow_any_instance_of(InstanceManagement::InstanceConfigurationHelper).to receive(:filtered_local_module_order).and_return([])
      end

      it 'does not export module' do
        data_exporter.perform
        expect(data_exporter).not_to receive(:export_module)
      end
    end
  end

  def sample_export_response
    {
      code: 200,
      body: [
        {
          'model_data': {
            'name': 'Demo department',
            'description': 'Demo department description',
            'domain_names': 'domain.com, domain1.com',
            'skip_domain_validation': false,
            'head_id': 'api_marker://User^1^',
            'prime_user_id': 'api_marker://User^2^',
            'members': ['api_marker://User^1^', 'api_marker://User^2^'],
            'api_name': 'demo_department'
          },
          'sandbox_data': {
            'api_markers': [
              {
                'model_namespace': 'User',
                'workspace_id': 1,
                'model_config': 'UserConfiguration',
                'marker_id': 'User^1^',
                'source_value': 184,
                'field_names': %w[head_id members],
                'count': 2,
                'marker_type': 0
              },
              {
                'model_namespace': 'User',
                'workspace_id': 1,
                'model_config': 'UserConfiguration',
                'marker_id': 'User^2^',
                'source_value': 185,
                'field_names': %w[prime_user_id members],
                'count': 2,
                'marker_type': 0
              }
            ]
          }
        }
      ]
    }
  end

  def setup_instance_service_and_mapping
    @instance_service = InstanceService.find_by(name: 'SampleService') || InstanceService.create!(
      name: 'SampleService', host_url: Faker::Internet.url, verified: true, is_remote: true
    )

    module_mapping_args = {
      instance_service_id: @instance_service.id,
      module_name: 'Itil::Department',
      module_config_name: 'DepartmentConfiguration',
      module_config_data: { global: true, has_dependency: true },
      status: 3,
    }

    @instance_service_module_mapping = InstanceServiceModuleMapping.find_by(
      module_config_name: 'DepartmentConfiguration'
    ) || InstanceServiceModuleMapping.create!(module_mapping_args)
  end

  describe '#process_exported_data' do
    let(:config_set) { FactoryBot.create(:config_set, target_instance_id: cloned_instance.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    let(:data_exporter) { described_class.new(config_set: config_set, clone_flow: false) }

    before do
      setup_instance_service_and_mapping
    end

    context 'when export_data is blank for a config_set_item' do
      it 'updates config_set_item status to system_failed with "Record not found" message' do
        config_set_item = FactoryBot.create(
          :config_set_item,
          config_set: config_set,
          entity_api_name: 'missing_record',
          entity_type: 'Itil::Department',
          status: :not_processed,
          module_type: 'DepartmentConfiguration'
        )

        export_data_arr = [
          {
            model_data: {
              name: 'Demo department',
              api_name: 'demo_department'
            }
          }
        ]

        config_set_items_batch = [config_set_item]
        module_handler = InstanceManagement::Core::ModuleFactory.get_handler('DepartmentConfiguration')

        data_exporter.send(:process_exported_data, module_handler, config_set_items_batch, export_data_arr)

        config_set_item.reload
        expect(config_set_item.status).to eq('system_failed')
        expect(config_set_item.export_exceptions).to eq('Record not found')
      end

      it 'skips to next item without calling store_module_data_local when export_data is blank' do
        config_set_item1 = FactoryBot.create(
          :config_set_item,
          config_set: config_set,
          entity_api_name: 'missing_record',
          entity_type: 'Itil::Department',
          status: :not_processed,
          module_type: 'DepartmentConfiguration'
        )

        config_set_item2 = FactoryBot.create(
          :config_set_item,
          config_set: config_set,
          entity_api_name: 'found_record',
          entity_type: 'Itil::Department',
          status: :not_processed,
          module_type: 'DepartmentConfiguration'
        )

        export_data_arr = [
          {
            model_data: {
              name: 'Found department',
              api_name: 'found_record'
            }
          }
        ]

        config_set_items_batch = [config_set_item1, config_set_item2]
        module_handler = InstanceManagement::Core::ModuleFactory.get_handler('DepartmentConfiguration')

        allow(data_exporter).to receive(:store_module_data_local)

        data_exporter.send(:process_exported_data, module_handler, config_set_items_batch, export_data_arr)

        expect(data_exporter).not_to have_received(:store_module_data_local).with(config_set_item1, anything, anything)
        expect(data_exporter).to have_received(:store_module_data_local).with(config_set_item2, anything, anything)

        expect(config_set_item1.reload.status).to eq('system_failed')
        expect(config_set_item2.reload.status).to eq('completed')
      end
    end
  end
end
