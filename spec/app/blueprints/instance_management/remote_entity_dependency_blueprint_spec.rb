# frozen_string_literal: true

require 'spec_helper'

RSpec.describe InstanceManagement::RemoteEntityDependencyBlueprint, type: :unit do
  let!(:account) { Account.current }
  let!(:workspace) { Workspace.current }

  after do
    InstanceManagement::InstanceConfiguration.where(module_type: %w[
      D42DeviceConfiguration
      D42AssetConfiguration
      D42ResourceConfiguration
      ParentModuleType
    ]).destroy_all
  end

  describe 'blueprint rendering' do
    let!(:parent_config) do
      InstanceManagement::InstanceConfiguration.create!(
        account_id: account.id,
        id: 999,
        entity_id: 999,
        entity_api_name: 'parent_entity_1',
        workspace_api_name: 'parent_workspace_1',
        entity_type: 'Parent',
        module_type: 'ParentModuleType',
        title: 'Parent Entity',
        visible: true
      )
    end

    let!(:instance_config) do
      InstanceManagement::InstanceConfiguration.create!(
        account_id: account.id,
        id: 123,
        entity_id: 123,
        entity_api_name: 'test_device_1',
        title: 'Test Device',
        workspace_api_name: workspace.api_name,
        entity_type: 'Device',
        module_type: 'D42DeviceConfiguration',
        parent_entity_api_name: 'parent_entity_1',
        parent_ws_api_name: 'parent_workspace_1',
        parent_module_type: 'ParentModuleType',
        visible: true
      )
    end

    context 'when rendering a remote entity dependency' do
      it 'includes entity_id field' do
        result = described_class.render_as_hash(instance_config)
        expect(result[:entity_id]).to eq(123)
      end

      it 'includes title field' do
        result = described_class.render_as_hash(instance_config)
        expect(result[:title]).to eq('Test Device')
      end

      it 'includes api_name field from entity_api_name' do
        result = described_class.render_as_hash(instance_config)
        expect(result[:api_name]).to eq('test_device_1')
      end

      it 'includes workspace_api_name field' do
        result = described_class.render_as_hash(instance_config)
        expect(result[:workspace_api_name]).to eq(workspace.api_name)
      end

      it 'includes entity_type field' do
        result = described_class.render_as_hash(instance_config)
        expect(result[:entity_type]).to eq('Device')
      end

      it 'includes module_type field' do
        result = described_class.render_as_hash(instance_config)
        expect(result[:module_type]).to eq('D42DeviceConfiguration')
      end

      it 'includes parent_entity_api_name field' do
        result = described_class.render_as_hash(instance_config)
        expect(result[:parent_entity_api_name]).to eq('parent_entity_1')
      end

      it 'includes parent_ws_api_name field' do
        result = described_class.render_as_hash(instance_config)
        expect(result[:parent_ws_api_name]).to eq('parent_workspace_1')
      end

      it 'includes parent_module_type field' do
        result = described_class.render_as_hash(instance_config)
        expect(result[:parent_module_type]).to eq('ParentModuleType')
      end

      it 'includes visible field' do
        result = described_class.render_as_hash(instance_config)
        expect(result[:visible]).to eq(true)
      end

      it 'renders all fields correctly in a single object' do
        result = described_class.render_as_hash(instance_config)

        expect(result).to include(
          entity_id: 123,
          title: 'Test Device',
          api_name: 'test_device_1',
          workspace_api_name: workspace.api_name,
          entity_type: 'Device',
          module_type: 'D42DeviceConfiguration',
          parent_entity_api_name: 'parent_entity_1',
          parent_ws_api_name: 'parent_workspace_1',
          parent_module_type: 'ParentModuleType',
          visible: true
        )
      end
    end

    context 'when entity_api_name is accessed via safe_send' do
      let!(:instance_config_with_safe_send) do
        InstanceManagement::InstanceConfiguration.create!(
          account_id: account.id,
          id: 456,
          entity_id: 456,
          entity_api_name: 'asset_api_name',
          title: 'Device with Safe Send',
          workspace_api_name: workspace.api_name,
          entity_type: 'Asset',
          module_type: 'D42AssetConfiguration',
          parent_entity_api_name: nil,
          parent_ws_api_name: nil,
          parent_module_type: nil,
          visible: false
        )
      end

      it 'correctly accesses entity_api_name' do
        result = described_class.render_as_hash(instance_config_with_safe_send)
        expect(result[:api_name]).to eq('asset_api_name')
      end

      it 'calls safe_send with entity_api_name method' do
        expect(instance_config_with_safe_send).to receive(:safe_send).with(:entity_api_name).and_call_original
        described_class.render_as_hash(instance_config_with_safe_send)
      end

      it 'executes safe_send(:entity_api_name) when rendering api_name field' do
        # This test ensures line 10 (object.safe_send(:entity_api_name)) is executed
        # without stubbing, allowing coverage tools to detect the line execution
        result = described_class.render_as_hash(instance_config_with_safe_send)
        expect(result[:api_name]).to eq('asset_api_name')
        expect(instance_config_with_safe_send.entity_api_name).to eq('asset_api_name')
      end

      it 'handles safe_send when object does not respond to entity_api_name' do
        allow(instance_config_with_safe_send).to receive(:safe_send).with(:entity_api_name).and_return(nil)
        result = described_class.render_as_hash(instance_config_with_safe_send)
        expect(result[:api_name]).to be_nil
      end
    end

    context 'when rendering with nil values' do
      let!(:instance_config_with_nils) do
        InstanceManagement::InstanceConfiguration.create!(
          account_id: account.id,
          id: 789,
          entity_id: 789,
          entity_api_name: 'resource_1',
          title: '',
          workspace_api_name: workspace.api_name,
          entity_type: 'Resource',
          module_type: 'D42ResourceConfiguration',
          parent_entity_api_name: nil,
          parent_ws_api_name: nil,
          parent_module_type: nil,
          visible: false
        )
      end

      it 'handles nil values correctly' do
        result = described_class.render_as_hash(instance_config_with_nils)

        expect(result).to include(
          entity_id: 789,
          title: '',
          api_name: 'resource_1',
          workspace_api_name: workspace.api_name,
          entity_type: 'Resource',
          module_type: 'D42ResourceConfiguration',
          parent_entity_api_name: nil,
          parent_ws_api_name: nil,
          parent_module_type: nil,
          visible: false
        )
      end
    end

    context 'when rendering collection' do
      let!(:first_instance_config) do
        InstanceManagement::InstanceConfiguration.create!(
          account_id: account.id,
          id: 1001,
          entity_id: 1001,
          entity_api_name: 'device_1',
          title: 'Device 1',
          workspace_api_name: workspace.api_name,
          entity_type: 'Device',
          module_type: 'D42DeviceConfiguration',
          parent_entity_api_name: nil,
          parent_ws_api_name: nil,
          parent_module_type: nil,
          visible: true
        )
      end

      let!(:second_instance_config) do
        InstanceManagement::InstanceConfiguration.create!(
          account_id: account.id,
          id: 1002,
          entity_id: 1002,
          entity_api_name: 'device_2',
          title: 'Device 2',
          workspace_api_name: workspace.api_name,
          entity_type: 'Device',
          module_type: 'D42DeviceConfiguration',
          parent_entity_api_name: nil,
          parent_ws_api_name: nil,
          parent_module_type: nil,
          visible: true
        )
      end

      it 'renders multiple entities correctly' do
        instance_configs = [first_instance_config, second_instance_config]
        result = described_class.render_as_hash(instance_configs)

        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result[0][:entity_id]).to eq(1001)
        expect(result[1][:entity_id]).to eq(1002)
        expect(result[0][:api_name]).to eq('device_1')
        expect(result[1][:api_name]).to eq('device_2')
      end
    end
  end
end
