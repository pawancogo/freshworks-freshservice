# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Core::Configuration, instance_management: true, type: :unit do
  let(:configuration) do
    Class.new(InstanceManagement::Core::Configuration) do
      def scoper
        []
      end

      def export(model)
        {}
      end

      def dependencies(model)
        []
      end

      def import(record, api_name, model_hash, import_options = {})
        [0, nil, nil, []]
      end
    end.new
  end

  let(:workspace) { Workspace.current }
  let(:source_workspace) { @source_account.workspaces.primary_workspace }
  let(:target_workspace) { @target_account.workspaces.primary_workspace }
  let(:group) { @source_account.groups.first }

  before do
    @source_account.make_current
    configuration.source_account_id = @source_account.id
    configuration.source_workspace = source_workspace
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
  end

  describe '#resolve_remote_config (private)' do
    let(:field_name) { :requester_group_id }
    let(:remote_entity_config) do
      {
        workspace_api_name: workspace.api_name,
        api_name: group.api_name
      }
    end

    context 'when field_value is blank' do
      it 'returns nil for nil value' do
        result = configuration.send(:resolve_remote_config, field_name, nil)
        expect(result).to be_nil
      end

      it 'returns empty string as is' do
        result = configuration.send(:resolve_remote_config, field_name, '')
        expect(result).to eq('')
      end
    end

    context 'when field_value is a String' do
      it 'returns the field_value as is' do
        result = configuration.send(:resolve_remote_config, field_name, 'simple_string')
        expect(result).to eq('simple_string')
      end
    end

    context 'when field_value is a Hash with valid mapping' do
      it 'processes hash with symbolized keys' do
        result = configuration.send(:resolve_remote_config, field_name, remote_entity_config)
        expect(result).to be_a(Integer).or be_nil
      end

      it 'processes hash with string keys' do
        string_key_config = {
          'workspace_api_name' => workspace.api_name,
          'api_name' => group.api_name
        }

        result = configuration.send(:resolve_remote_config, field_name, string_key_config)
        expect(result).to be_a(Integer).or be_nil
      end

      it 'deep symbolizes keys in field_value' do
        string_key_config = {
          'workspace_api_name' => workspace.api_name,
          'api_name' => group.api_name
        }

        expect(string_key_config).to receive(:deep_symbolize_keys).and_call_original
        configuration.send(:resolve_remote_config, field_name, string_key_config)
      end

      it 'sets module_type, entity_type, and workspace_api_name in options and calls resolve_remote' do
        expect(configuration).to receive(:resolve_remote).with(
          group.api_name,
          hash_including(
            module_type: 'D42AssetConfiguration',
            entity_type: 'Asset',
            workspace_api_name: workspace.api_name
          )
        ).and_call_original

        configuration.send(:resolve_remote_config, 'associated_d42_asset_ids', remote_entity_config)
      end
    end

    context 'when config_mapping is blank' do
      it 'returns nil for unknown field' do
        result = configuration.send(:resolve_remote_config, :unknown_field_that_does_not_exist, remote_entity_config)
        expect(result).to be_nil
      end

      it 'returns nil when REMOTE_FIELD_ENTITY_MAP lookup returns nil' do
        field_name = :non_existent_field_in_map
        expect(InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP[field_name]).to be_nil

        result = configuration.send(:resolve_remote_config, field_name, remote_entity_config)
        expect(result).to be_nil
      end

      it 'handles nil config_mapping gracefully with safe navigation operator' do
        field_name = :some_random_field_name
        # allow(InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP).to receive(:[]).and_return(nil)

        result = configuration.send(:resolve_remote_config, field_name, remote_entity_config)
        expect(result).to be_nil
      end
    end

    context 'when config_mapping is present and options are set' do
      let(:d42_field_name) { :associated_d42_device_ids }
      let(:d42_remote_config) do
        {
          workspace_api_name: workspace.api_name,
          api_name: 'test_device_api_name'
        }
      end

      it 'sets options[:module_type] from config_mapping[:module_type]' do
        options = {}
        allow(configuration).to receive(:resolve_remote) do |_api_name, opts|
          expect(opts[:module_type]).to eq('D42DeviceConfiguration')
          expect(opts[:module_type]).to eq(InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP[d42_field_name][:module_type])
          nil
        end

        configuration.send(:resolve_remote_config, d42_field_name, d42_remote_config, options)
      end

      it 'sets options[:entity_type] from config_mapping[:entity_type]' do
        options = {}
        allow(configuration).to receive(:resolve_remote) do |_api_name, opts|
          expect(opts[:entity_type]).to eq('Device')
          expect(opts[:entity_type]).to eq(InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP[d42_field_name][:entity_type])
          nil
        end

        configuration.send(:resolve_remote_config, d42_field_name, d42_remote_config, options)
      end

      it 'sets options[:workspace_api_name] from field_value[:workspace_api_name]' do
        options = {}
        allow(configuration).to receive(:resolve_remote) do |_api_name, opts|
          expect(opts[:workspace_api_name]).to eq(workspace.api_name)
          expect(opts[:workspace_api_name]).to eq(d42_remote_config[:workspace_api_name])
          nil
        end

        configuration.send(:resolve_remote_config, d42_field_name, d42_remote_config, options)
      end

      it 'calls resolve_remote with field_value[:api_name] and updated options' do
        options = {}
        expect(configuration).to receive(:resolve_remote).with(
          'test_device_api_name',
          hash_including(
            module_type: 'D42DeviceConfiguration',
            entity_type: 'Device',
            workspace_api_name: workspace.api_name
          )
        ).and_return(123)

        result = configuration.send(:resolve_remote_config, d42_field_name, d42_remote_config, options)
        expect(result).to eq(123)
      end

      it 'preserves existing options when setting new ones' do
        options = { existing_option: 'existing_value' }
        allow(configuration).to receive(:resolve_remote) do |_api_name, opts|
          expect(opts[:existing_option]).to eq('existing_value')
          expect(opts[:module_type]).to eq('D42DeviceConfiguration')
          expect(opts[:entity_type]).to eq('Device')
          nil
        end

        configuration.send(:resolve_remote_config, d42_field_name, d42_remote_config, options)
      end

      it 'handles field_value with string keys for workspace_api_name' do
        string_key_config = {
          'workspace_api_name' => workspace.api_name,
          'api_name' => 'test_device_api_name'
        }
        options = {}

        allow(configuration).to receive(:resolve_remote) do |_api_name, opts|
          expect(opts[:workspace_api_name]).to eq(workspace.api_name)
          nil
        end

        configuration.send(:resolve_remote_config, d42_field_name, string_key_config, options)
      end

      it 'calls resolve_remote with nil api_name when field_value[:api_name] is nil' do
        config_with_nil_api_name = {
          workspace_api_name: workspace.api_name,
          api_name: nil
        }
        options = {}

        expect(configuration).to receive(:resolve_remote).with(nil, anything).and_return(nil)

        result = configuration.send(:resolve_remote_config, d42_field_name, config_with_nil_api_name, options)
        expect(result).to be_nil
      end

      it 'sets workspace_api_name to nil when field_value[:workspace_api_name] is nil' do
        config_with_nil_workspace = {
          workspace_api_name: nil,
          api_name: 'test_device_api_name'
        }
        options = {}

        allow(configuration).to receive(:resolve_remote) do |_api_name, opts|
          expect(opts[:workspace_api_name]).to be_nil
          nil
        end

        configuration.send(:resolve_remote_config, d42_field_name, config_with_nil_workspace, options)
      end
    end
  end

  describe '#resolve_remote (private)' do
    let(:api_name) { group.api_name }
    let(:options) do
      {
        module_type: 'AgentGroupConfiguration',
        entity_type: 'Group',
        workspace_api_name: workspace.api_name
      }
    end

    context 'when api_name is blank' do
      it 'returns nil for nil api_name' do
        result = configuration.send(:resolve_remote, nil, options)
        expect(result).to be_nil
      end

      it 'returns nil for empty string api_name' do
        result = configuration.send(:resolve_remote, '', options)
        expect(result).to be_nil
      end
    end

    context 'when options are invalid' do
      it 'returns nil when module_type is missing' do
        invalid_options = options.except(:module_type)
        result = configuration.send(:resolve_remote, api_name, invalid_options)
        expect(result).to be_nil
      end

      it 'returns nil when entity_type is missing' do
        invalid_options = options.except(:entity_type)
        result = configuration.send(:resolve_remote, api_name, invalid_options)
        expect(result).to be_nil
      end

      it 'returns nil when workspace_api_name is missing' do
        invalid_options = options.except(:workspace_api_name)
        result = configuration.send(:resolve_remote, api_name, invalid_options)
        expect(result).to be_nil
      end
    end

    context 'when workspace is not found' do
      let(:invalid_workspace_options) do
        {
          module_type: 'AgentGroupConfiguration',
          entity_type: 'Group',
          workspace_api_name: 'non_existent_workspace_xyz_123'
        }
      end

      it 'returns nil for non-existent workspace' do
        result = configuration.send(:resolve_remote, api_name, invalid_workspace_options)
        expect(result).to be_nil
      end

      it 'returns nil when allow_missing_workspace is present' do
        invalid_options = invalid_workspace_options.merge(allow_missing_workspace: true)
        result = configuration.send(:resolve_remote, api_name, invalid_options)
        expect(result).to be_nil
      end
    end

    context 'when workspace is found but resolve should be skipped' do
      it 'returns the api_name when skip_resolve returns true' do
        configuration.source_account_id = @source_account.id
        workspace.skip_resolve_api_name(options[:module_type], api_name)

        result = configuration.send(:resolve_remote, api_name, options)
        expect(result).to eq(api_name)
      end
    end

    context 'when workspace is found and resolve should proceed' do
      it 'resolves from cache when available' do
        group.safe_send(:populate_configuration)
        workspace.cache_configuration(:AgentGroupConfiguration, group.api_name, group.id)

        result = configuration.send(:resolve_remote, api_name, options)
        expect(result).to eq(group.id)
      end

      it 'handles missing dependencies for selective sync' do
        configuration.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
        non_existent_api = 'non_existent_group_api_name_xyz'

        expect do
          configuration.send(:resolve_remote, non_existent_api, options)
        end.to raise_error(InstanceManagement::Exceptions::MissingDependencyException)
      end

      it 'marks partially completed when dependency is missing for clone_account' do
        configuration.operation_context = InstanceManagement::ConfigSet.operation_contexts[:clone_account]
        non_existent_api = 'non_existent_group_api_name_xyz'

        result = configuration.send(:resolve_remote, non_existent_api, options)

        expect(result).to be_nil
        expect(configuration.import_status).to eq(:partially_completed)
        expect(configuration.unresoved_dependencies).to include(
          hash_including(
            workspace_api_name: workspace.api_name,
            module_type: 'AgentGroupConfiguration',
            api_name: non_existent_api
          )
        )
      end

      it 'does not mark as partially completed when no_retry is true' do
        configuration.operation_context = InstanceManagement::ConfigSet.operation_contexts[:clone_account]
        non_existent_api = 'non_existent_group_api_name_xyz'

        result = configuration.send(:resolve_remote, non_existent_api, options.merge(no_retry: true))

        expect(result).to be_nil
        expect(configuration.import_status).to be_nil
      end
    end

    context 'when operation_context is selective_sync' do
      before do
        configuration.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      end

      it 'raises exception for missing dependency without save_partially_completed' do
        non_existent_api = 'non_existent_group_xyz'

        expect do
          configuration.send(:resolve_remote, non_existent_api, options)
        end.to raise_error(InstanceManagement::Exceptions::MissingDependencyException)
      end
    end

    context 'when operation_context is not selective_sync' do
      before do
        configuration.operation_context = InstanceManagement::ConfigSet.operation_contexts[:clone_account]
      end

      it 'adds save_partially_completed option automatically' do
        non_existent_api = 'non_existent_group_xyz'

        result = configuration.send(:resolve_remote, non_existent_api, options)

        expect(result).to be_nil
        expect(configuration.import_status).to eq(:partially_completed)
      end
    end
  end

  describe 'private methods' do
    describe '#setup_options_for_sync' do
      context 'when not selective_sync' do
        before do
          configuration.operation_context = InstanceManagement::ConfigSet.operation_contexts[:clone_account]
        end

        it 'adds save_partially_completed option' do
          options = {}
          configuration.send(:setup_options_for_sync, options)
          expect(options[:save_partially_completed]).to be true
        end
      end

      context 'when selective_sync' do
        before do
          configuration.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
        end

        it 'does not add save_partially_completed option' do
          options = {}
          configuration.send(:setup_options_for_sync, options)
          expect(options[:save_partially_completed]).to be_nil
        end
      end
    end

    describe '#valid_remote_options?' do
      it 'returns true when all required options are present' do
        options = {
          module_type: 'TestModule',
          entity_type: 'TestEntity',
          workspace_api_name: 'test_workspace'
        }
        result = configuration.send(:valid_remote_options?, options)
        expect(result).to be true
      end

      it 'returns false when module_type is missing' do
        options = {
          entity_type: 'TestEntity',
          workspace_api_name: 'test_workspace'
        }
        result = configuration.send(:valid_remote_options?, options)
        expect(result).to be false
      end

      it 'returns false when entity_type is missing' do
        options = {
          module_type: 'TestModule',
          workspace_api_name: 'test_workspace'
        }
        result = configuration.send(:valid_remote_options?, options)
        expect(result).to be false
      end

      it 'returns false when workspace_api_name is missing' do
        options = {
          module_type: 'TestModule',
          entity_type: 'TestEntity'
        }
        result = configuration.send(:valid_remote_options?, options)
        expect(result).to be false
      end
    end

    describe '#extract_remote_params' do
      it 'extracts module_type, entity_type, and workspace_api_name from options' do
        options = {
          module_type: 'TestModule',
          entity_type: 'TestEntity',
          workspace_api_name: 'test_workspace'
        }

        result = configuration.send(:extract_remote_params, options)

        expect(result).to eq(%w[TestModule TestEntity test_workspace])
      end
    end

    describe '#find_and_validate_workspace' do
      let(:module_type) { 'AgentGroupConfiguration' }
      let(:api_name) { 'test_api' }
      let(:entity_type) { 'Group' }
      let(:options) { {} }

      context 'when workspace is found' do
        it 'returns the workspace' do
          result = configuration.send(:find_and_validate_workspace, workspace.api_name, module_type, api_name, entity_type, options)
          expect(result).to eq(workspace)
        end
      end

      context 'when workspace is not found' do
        it 'returns nil for non-existent workspace' do
          result = configuration.send(:find_and_validate_workspace, 'non_existent_ws_xyz', module_type, api_name, entity_type, options)
          expect(result).to be_nil
        end

        it 'returns nil when allow_missing_workspace is present' do
          options[:allow_missing_workspace] = true

          result = configuration.send(:find_and_validate_workspace, 'non_existent_ws_xyz', module_type, api_name, entity_type, options)

          expect(result).to be_nil
        end
      end
    end

    describe '#log_workspace_not_found' do
      it 'logs workspace not found message' do
        expect do
          configuration.send(:log_workspace_not_found, 'TestModule', 'test_api', 'TestEntity', {})
        end.not_to raise_error
      end
    end

    describe '#should_skip_resolve?' do
      let(:module_type) { 'AgentGroupConfiguration' }
      let(:api_name) { group.api_name }
      let(:entity_type) { 'Group' }
      let(:options) { {} }

      it 'returns false when not in skip list' do
        allow(configuration).to receive(:workspace_config_migration?).and_return(false)
        allow(Workspace.current).to receive(:fetch_skip_resolve_list).and_return([])
        configuration.source_account_id = @source_account.id

        result = configuration.send(:should_skip_resolve?, module_type, api_name, entity_type, options)
        expect(result).to be false
      end

      it 'returns true when in skip list' do
        configuration.source_account_id = @source_account.id
        workspace.skip_resolve_api_name(module_type, api_name)

        result = configuration.send(:should_skip_resolve?, module_type, api_name, entity_type, options)
        expect(result).to be true
      end
    end

    describe '#log_skip_resolve_check' do
      it 'logs skip resolve check information' do
        expect do
          configuration.send(:log_skip_resolve_check, 'TestModule', 'test_api', 'TestEntity', true, {})
        end.not_to raise_error
      end
    end

    describe '#normalize_result' do
      context 'when result is a numeric string' do
        it 'returns integer when string represents a valid integer' do
          result = configuration.send(:normalize_result, '123')
          expect(result).to eq(123)
          expect(result).to be_a(Integer)
        end

        it 'returns integer for zero string' do
          result = configuration.send(:normalize_result, '0')
          expect(result).to eq(0)
          expect(result).to be_a(Integer)
        end

        it 'returns integer for negative number string' do
          result = configuration.send(:normalize_result, '-456')
          expect(result).to eq(-456)
          expect(result).to be_a(Integer)
        end

        it 'returns integer for large number string' do
          result = configuration.send(:normalize_result, '999999')
          expect(result).to eq(999999)
          expect(result).to be_a(Integer)
        end
      end

      context 'when result is already an integer' do
        it 'returns the integer as-is' do
          result = configuration.send(:normalize_result, 123)
          expect(result).to eq(123)
          expect(result).to be_a(Integer)
        end

        it 'returns zero integer as-is' do
          result = configuration.send(:normalize_result, 0)
          expect(result).to eq(0)
          expect(result).to be_a(Integer)
        end
      end

      context 'when result is a non-numeric string' do
        it 'returns string as-is for alphabetic string' do
          result = configuration.send(:normalize_result, 'abc')
          expect(result).to eq('abc')
          expect(result).to be_a(String)
        end

        it 'returns string as-is for alphanumeric string' do
          result = configuration.send(:normalize_result, 'abc123')
          expect(result).to eq('abc123')
          expect(result).to be_a(String)
        end

        it 'returns string as-is for empty string' do
          result = configuration.send(:normalize_result, '')
          expect(result).to eq('')
          expect(result).to be_a(String)
        end

        it 'returns string as-is for string with special characters' do
          result = configuration.send(:normalize_result, 'test-123')
          expect(result).to eq('test-123')
          expect(result).to be_a(String)
        end
      end

      context 'when result is a float string' do
        it 'returns string as-is for float string' do
          result = configuration.send(:normalize_result, '123.45')
          expect(result).to eq('123.45')
          expect(result).to be_a(String)
        end

        it 'returns string as-is for negative float string' do
          result = configuration.send(:normalize_result, '-123.45')
          expect(result).to eq('-123.45')
          expect(result).to be_a(String)
        end
      end

      context 'when result is a string with leading zeros' do
        it 'returns string as-is when round-trip conversion changes value' do
          result = configuration.send(:normalize_result, '0123')
          expect(result).to eq('0123')
          expect(result).to be_a(String)
        end
      end

      context 'when result is nil' do
        it 'returns nil' do
          result = configuration.send(:normalize_result, nil)
          expect(result).to be_nil
        end
      end

      context 'when result is a float' do
        it 'returns float as-is' do
          result = configuration.send(:normalize_result, 123.45)
          expect(result).to eq(123.45)
          expect(result).to be_a(Float)
        end
      end
    end
  end

  describe '#resolve_data_remotely' do
    let(:workspace) { Workspace.current }
    let(:module_type) { 'AgentGroupConfiguration' }
    let(:model_namespace) { 'Group' }
    let(:api_name) { 'test_group' }

    context 'when model_namespace is blank' do
      it 'returns nil' do
        result = configuration.resolve_data_remotely(workspace, module_type, nil, api_name)
        expect(result).to be_nil
      end
    end

    context 'when module_type is blank' do
      it 'returns nil' do
        result = configuration.resolve_data_remotely(workspace, nil, model_namespace, api_name)
        expect(result).to be_nil
      end
    end

    context 'when service_module is not found' do
      it 'returns nil' do
        allow(InstanceServiceModuleMapping).to receive_message_chain(:live_modules, :find_by).and_return(nil)
        result = configuration.resolve_data_remotely(workspace, module_type, model_namespace, api_name)
        expect(result).to be_nil
      end
    end

    context 'when instance_service is blank' do
      let(:service_module) { double('ServiceModule', instance_service: nil) }

      it 'returns nil' do
        allow(InstanceServiceModuleMapping).to receive_message_chain(:live_modules, :find_by).and_return(service_module)
        result = configuration.resolve_data_remotely(workspace, module_type, model_namespace, api_name)
        expect(result).to be_nil
      end
    end

    context 'when instance_service is not remote' do
      let(:instance_service) { double('InstanceService', is_remote?: false) }
      let(:service_module) { double('ServiceModule', instance_service: instance_service) }

      it 'returns nil' do
        allow(InstanceServiceModuleMapping).to receive_message_chain(:live_modules, :find_by).and_return(service_module)
        result = configuration.resolve_data_remotely(workspace, module_type, model_namespace, api_name)
        expect(result).to be_nil
      end
    end

    context 'when instance_service is remote and valid' do
      let(:instance_service) { double('InstanceService', is_remote?: true, resolve_field_to_value: 123) }
      let(:service_module) { double('ServiceModule', instance_service: instance_service) }

      before do
        allow(InstanceServiceModuleMapping).to receive_message_chain(:live_modules, :find_by).with(module_config_name: module_type).and_return(service_module)
      end

      it 'calls resolve_field_to_value with correct arguments' do
        field_args = { source_by: :api_name, source_value: api_name, field_name: :id }
        expect(instance_service).to receive(:resolve_field_to_value).with(model_namespace, field_args).and_return(123)

        result = configuration.resolve_data_remotely(workspace, module_type, model_namespace, api_name)
        expect(result).to eq(123)
      end

      it 'logs the resolve operation' do
        expect(Rails.logger).to receive(:info).with(/RESOLVE_DATA_REMOTELY/)
        expect(Rails.logger).to receive(:info).with(/RESOLVE_DATA_REMOTELY_RESULT/)

        configuration.resolve_data_remotely(workspace, module_type, model_namespace, api_name)
      end
    end

    context 'when an error occurs' do
      let(:instance_service) { double('InstanceService', is_remote?: true) }
      let(:service_module) { double('ServiceModule', instance_service: instance_service) }

      before do
        allow(InstanceServiceModuleMapping).to receive_message_chain(:live_modules, :find_by).and_return(service_module)
        allow(instance_service).to receive(:resolve_field_to_value).and_raise(StandardError.new('Test error'))
      end

      it 'catches the error and returns nil' do
        result = configuration.resolve_data_remotely(workspace, module_type, model_namespace, api_name)
        expect(result).to be_nil
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:info).with(/RESOLVE_DATA_REMOTELY/)
        expect(Rails.logger).to receive(:error).with(/Error in resolve_data_remotely/)
        expect(Rails.logger).to receive(:error).with(kind_of(String))

        configuration.resolve_data_remotely(workspace, module_type, model_namespace, api_name)
      end
    end
  end
end
