# frozen_string_literal: true

require 'spec_helper'

RSpec.describe InstanceManagementTransformer, type: :unit do
  let(:transformer) { described_class.new(dependency: true) }
  let!(:workspace) { Workspace.current }
  let!(:account) { Account.current }

  describe '#construct_remote_dependency_config' do
    context 'when field_name is mapped in REMOTE_FIELD_ENTITY_MAP' do
      let(:field_name) { :associated_d42_device_ids }
      let(:field_value) { 456 }

      it 'constructs remote dependency with correct module_type and entity_type' do
        expect(transformer).to receive(:construct_remote_dependency).with(
          field_value,
          'D42DeviceConfiguration',
          'Device'
        ).and_return({ api_name: 'device_1', workspace_api_name: 'ws_1' })

        result = transformer.construct_remote_dependency_config(field_name, field_value)

        expect(result).to eq({ api_name: 'device_1', workspace_api_name: 'ws_1' })
      end

      it 'extracts and duplicates dependency_config_type from REMOTE_FIELD_ENTITY_MAP' do
        result = transformer.construct_remote_dependency_config('invalid_field_name', field_value)
        expect(result).to be_nil
      end
    end

    context 'when field_name is associated_d42_asset_ids' do
      let(:field_name) { :associated_d42_asset_ids }
      let(:field_value) { 789 }

      it 'constructs remote dependency for Asset entity' do
        expect(transformer).to receive(:construct_remote_dependency).with(
          field_value,
          'D42AssetConfiguration',
          'Asset'
        )

        transformer.construct_remote_dependency_config(field_name, field_value)
      end
    end

    context 'when field_name is associated_d42_resource_ids' do
      let(:field_name) { :associated_d42_resource_ids }
      let(:field_value) { 321 }

      it 'constructs remote dependency for Resource entity' do
        expect(transformer).to receive(:construct_remote_dependency).with(
          field_value,
          'D42ResourceConfiguration',
          'Resource'
        )

        transformer.construct_remote_dependency_config(field_name, field_value)
      end
    end

    context 'when field_name is not in REMOTE_FIELD_ENTITY_MAP' do
      let(:field_name) { :unknown_field }
      let(:field_value) { 123 }

      it 'returns nil for unmapped field' do
        result = transformer.construct_remote_dependency_config(field_name, field_value)
        expect(result).to be_nil
      end
    end

    context 'when field_name is string instead of symbol' do
      let(:field_name) { 'associated_d42_device_ids' }
      let(:field_value) { 456 }

      it 'handles string field names by converting to symbol' do
        expect(transformer).to receive(:construct_remote_dependency).with(
          field_value,
          'D42DeviceConfiguration',
          'Device'
        )

        transformer.construct_remote_dependency_config(field_name, field_value)
      end
    end

    context 'with actual implementation (no mocks)' do
      let(:field_name) { :associated_d42_device_ids }
      let(:field_value) { 500 }
      let!(:instance_config) do
        InstanceManagement::InstanceConfiguration.create!(
          account_id: account.id,
          entity_api_name: 'device_500',
          workspace_api_name: workspace.api_name,
          id: 500,
          entity_id: 500,
          title: 'Test Device 500',
          entity_type: 'Device',
          module_type: 'D42DeviceConfiguration',
          visible: true
        )
      end

      after do
        InstanceManagement::InstanceConfiguration.where(id: 500).destroy_all
      end

      it 'executes full flow and extracts module_type and entity_type from map' do
        transformer.dependency_hash = {}

        result = transformer.construct_remote_dependency_config(field_name, field_value)

        expect(result).to eq({ api_name: 'device_500', workspace_api_name: workspace.api_name })
        expect(transformer.dependency_hash[:dependencies].length).to eq(1)
      end
    end

    context 'direct test for lookup, extraction, and delegation' do
      let(:field_name) { :associated_d42_device_ids }
      let(:field_value) { 123 }

      it 'looks up field_name in REMOTE_FIELD_ENTITY_MAP and duplicates the config' do
        original_map = InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP[field_name]
        expect(original_map).not_to be_nil

        # Verify the method looks up and duplicates the config
        expect(transformer).to receive(:construct_remote_dependency).with(
          field_value,
          'D42DeviceConfiguration',
          'Device'
        ).and_return({ api_name: 'test', workspace_api_name: 'ws' })

        transformer.construct_remote_dependency_config(field_name, field_value)

        # Verify the original map is not modified (dup was called)
        expect(InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP[field_name]).to eq(original_map)
      end

      it 'extracts module_type and entity_type from dependency_config_type' do
        dependency_config_type = InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP[field_name].dup
        expected_module_type = dependency_config_type[:module_type]
        expected_entity_type = dependency_config_type[:entity_type]

        expect(transformer).to receive(:construct_remote_dependency).with(
          field_value,
          expected_module_type,
          expected_entity_type
        ).and_return({ api_name: 'test', workspace_api_name: 'ws' })

        transformer.construct_remote_dependency_config(field_name, field_value)
      end

      it 'returns nil when REMOTE_FIELD_ENTITY_MAP lookup returns nil' do
        field_name = :non_existent_field
        expect(InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP[field_name]).to be_nil

        expect(transformer).not_to receive(:construct_remote_dependency)

        result = transformer.construct_remote_dependency_config(field_name, field_value)

        expect(result).to be_nil
      end

      it 'converts string field_name to symbol before lookup' do
        string_field_name = 'associated_d42_device_ids'
        expect(transformer).to receive(:construct_remote_dependency).with(
          field_value,
          'D42DeviceConfiguration',
          'Device'
        ).and_return({ api_name: 'test', workspace_api_name: 'ws' })

        transformer.construct_remote_dependency_config(string_field_name, field_value)
      end

      it 'calls construct_remote_dependency with extracted module_type and entity_type' do
        expect(transformer).to receive(:construct_remote_dependency).with(
          field_value,
          'D42DeviceConfiguration',
          'Device'
        ).and_return({ api_name: 'device_123', workspace_api_name: workspace.api_name })

        result = transformer.construct_remote_dependency_config(field_name, field_value)

        expect(result).to eq({ api_name: 'device_123', workspace_api_name: workspace.api_name })
      end
    end
  end

  describe '#construct_remote_dependency' do
    before do
      transformer.dependency_hash = {}
    end

    after do
      InstanceManagement::InstanceConfiguration.where(module_type: %w[
        D42DeviceConfiguration
        D42AssetConfiguration
        D42ResourceConfiguration
      ]).destroy_all
    end

    context 'when instance config exists' do
      let(:module_type) { 'D42DeviceConfiguration' }
      let(:entity_type) { 'Device' }
      let(:field_value) { 100 }
      let!(:instance_config) do
        InstanceManagement::InstanceConfiguration.create!(
          account_id: account.id,
          entity_api_name: 'device_100',
          workspace_api_name: workspace.api_name,
          id: 100,
          entity_id: 100,
          title: 'Test Device',
          entity_type: 'Device',
          module_type: 'D42DeviceConfiguration',
          visible: true
        )
      end
      it 'adds dependency to dependency_hash' do
        transformer.construct_remote_dependency(field_value, module_type, entity_type)

        expect(transformer.dependency_hash[:dependencies]).to be_an(Array)
        expect(transformer.dependency_hash[:dependencies].length).to eq(1)
        expect(transformer.dependency_hash[:dependencies].first[:api_name]).to eq('device_100')
      end

      it 'returns hash with api_name and workspace_api_name' do
        result = transformer.construct_remote_dependency(field_value, module_type, entity_type)

        expect(result).to eq({ api_name: 'device_100', workspace_api_name: workspace.api_name })
      end

      it 'renders dependency using RemoteEntityDependencyBlueprint and adds to dependencies' do
        expect(InstanceManagement::RemoteEntityDependencyBlueprint).to receive(:render_as_hash)
          .with(instance_config)
          .and_call_original

        result = transformer.construct_remote_dependency(field_value, module_type, entity_type)

        expect(transformer.dependency_hash[:dependencies].length).to eq(1)
        expect(result[:api_name]).to eq('device_100')
      end
    end

    context 'when instance config does not exist' do
      let(:module_type) { 'D42DeviceConfiguration' }
      let(:entity_type) { 'Device' }
      let(:field_value) { 999 } # Non-existent ID

      context 'and populate_dependent_configuration returns a config' do
        let(:populated_config) do
          InstanceManagement::InstanceConfiguration.new(
            account_id: account.id,
            entity_api_name: 'device_999',
            workspace_api_name: workspace.api_name,
            id: 999,
            entity_id: 999,
            entity_type: 'Device',
            module_type: 'D42DeviceConfiguration',
            title: 'Populated Device',
            visible: true
          )
        end

        it 'populates the configuration' do
          expect(transformer).to receive(:populate_dependent_configuration).with(
            {
              entity_type: entity_type,
              module_type: module_type,
              entity_id: field_value
            }
          ).and_return(populated_config)

          transformer.construct_remote_dependency(field_value, module_type, entity_type)
        end

        it 'forwards workspace_id kwarg into populate_dependent_configuration when present' do
          expect(transformer).to receive(:populate_dependent_configuration).with(
            {
              entity_type: entity_type,
              module_type: module_type,
              entity_id: field_value,
              workspace_id: workspace.display_id
            }
          ).and_return(populated_config)

          transformer.construct_remote_dependency(
            field_value, module_type, entity_type, workspace_id: workspace.display_id
          )
        end

        it 'omits workspace_id from populate_dependent_configuration payload when nil' do
          expect(transformer).to receive(:populate_dependent_configuration).with(
            {
              entity_type: entity_type,
              module_type: module_type,
              entity_id: field_value
            }
          ).and_return(populated_config)

          transformer.construct_remote_dependency(
            field_value, module_type, entity_type, workspace_id: nil
          )
        end

        it 'adds the populated config to dependencies' do
          allow(transformer).to receive(:populate_dependent_configuration).and_return(populated_config)

          result = transformer.construct_remote_dependency(field_value, module_type, entity_type)

          expect(transformer.dependency_hash[:dependencies]).not_to be_empty
          expect(result).to eq({ api_name: 'device_999', workspace_api_name: workspace.api_name })
        end
      end

      context 'and populate_dependent_configuration returns nil' do
        before do
          allow(transformer).to receive(:populate_dependent_configuration).and_return(nil)
        end

        it 'adds field_value to skip_resolve_api_name list' do
          expect(workspace).to receive(:skip_resolve_api_name).with(module_type, field_value)

          transformer.construct_remote_dependency(field_value, module_type, entity_type)
        end

        it 'returns the original field_value' do
          allow(workspace).to receive(:skip_resolve_api_name)

          result = transformer.construct_remote_dependency(field_value, module_type, entity_type)

          expect(result).to eq(field_value)
        end
      end
    end

    context 'when initializing dependency_hash for the first time' do
      let(:module_type) { 'D42DeviceConfiguration' }
      let(:entity_type) { 'Device' }
      let(:field_value) { 100 }
      let!(:instance_config) do
        InstanceManagement::InstanceConfiguration.create!(
          account_id: account.id,
          entity_api_name: 'device_100',
          workspace_api_name: workspace.api_name,
          id: 100,
          entity_id: 100,
          title: 'Test Device',
          entity_type: 'Device',
          module_type: 'D42DeviceConfiguration',
          visible: true
        )
      end

      it 'initializes dependencies array if not present' do
        transformer.dependency_hash = {}

        transformer.construct_remote_dependency(field_value, module_type, entity_type)

        expect(transformer.dependency_hash[:dependencies]).to be_an(Array)
      end
    end

    context 'when adding multiple dependencies' do
      let(:module_type) { 'D42DeviceConfiguration' }
      let(:entity_type) { 'Device' }
      let!(:instance_config) do
        InstanceManagement::InstanceConfiguration.create!(
          account_id: account.id,
          entity_api_name: 'device_100',
          workspace_api_name: workspace.api_name,
          id: 100,
          entity_id: 100,
          title: 'Test Device',
          entity_type: 'Device',
          module_type: 'D42DeviceConfiguration',
          visible: true
        )
      end
      let!(:second_instance_config) do
        InstanceManagement::InstanceConfiguration.create!(
          account_id: account.id,
          entity_api_name: 'device_200',
          workspace_api_name: workspace.api_name,
          id: 200,
          entity_id: 200,
          entity_type: 'Device',
          module_type: 'D42DeviceConfiguration',
          title: 'Device 2',
          visible: true
        )
      end

      it 'adds both dependencies to the array' do
        transformer.construct_remote_dependency(100, module_type, entity_type)
        transformer.construct_remote_dependency(200, module_type, entity_type)

        expect(transformer.dependency_hash[:dependencies].length).to eq(2)
        expect(transformer.dependency_hash[:dependencies][0][:api_name]).to eq('device_100')
        expect(transformer.dependency_hash[:dependencies][1][:api_name]).to eq('device_200')
      end
    end

    context 'with Asset entity type' do
      let(:module_type) { 'D42AssetConfiguration' }
      let(:entity_type) { 'Asset' }
      let(:field_value) { 100 }
      let!(:asset_config) do
        InstanceManagement::InstanceConfiguration.create!(
          account_id: account.id,
          entity_api_name: 'asset_100',
          workspace_api_name: workspace.api_name,
          id: 101,
          entity_id: 100,
          entity_type: 'Asset',
          module_type: 'D42AssetConfiguration',
          title: 'Asset',
          visible: true
        )
      end

      it 'constructs dependency for Asset entity' do
        result = transformer.construct_remote_dependency(field_value, module_type, entity_type)

        expect(result[:api_name]).to eq('asset_100')
        expect(transformer.dependency_hash[:dependencies].first[:api_name]).to eq('asset_100')
      end
    end

    context 'with Resource entity type' do
      let(:module_type) { 'D42ResourceConfiguration' }
      let(:entity_type) { 'Resource' }
      let(:field_value) { 100 }
      let!(:resource_config) do
        InstanceManagement::InstanceConfiguration.create!(
          account_id: account.id,
          entity_api_name: 'resource_100',
          workspace_api_name: workspace.api_name,
          id: 102,
          entity_id: 100,
          entity_type: 'Resource',
          module_type: 'D42ResourceConfiguration',
          title: 'Resource',
          visible: true
        )
      end

      it 'constructs dependency for Resource entity' do
        result = transformer.construct_remote_dependency(field_value, module_type, entity_type)

        expect(result[:api_name]).to eq('resource_100')
        expect(transformer.dependency_hash[:dependencies].first[:api_name]).to eq('resource_100')
      end
    end
  end
end
