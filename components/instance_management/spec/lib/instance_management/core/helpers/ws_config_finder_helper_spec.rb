# frozen_string_literal: true

RSpec.describe InstanceManagement::Core::Helpers::WsConfigFinderHelper do
  let(:dummy_class) { Class.new { extend InstanceManagement::Core::Helpers::WsConfigFinderHelper } }
  let(:config1) { instance_double(InstanceManagement::InstanceConfiguration, module_type: 'ModuleA', entity_api_name: 'entity_1', workspace_api_name: 'global_workspace') }
  let(:config2) { instance_double(InstanceManagement::InstanceConfiguration, module_type: 'AgentGroupConfiguration', entity_api_name: 'entity_2', workspace_api_name: 'test_workspace') }
  let(:config3) { instance_double(InstanceManagement::InstanceConfiguration, module_type: 'ModuleB', entity_api_name: 'entity_3', workspace_api_name: 'test_workspace') }
  let(:config_set) { double(InstanceManagement::ConfigSet, source_account: Account.current, target_workspace: Workspace.primary_workspace) }
  let(:account) { Account.current }
  let(:workspace) { Workspace.primary_workspace }
  let(:instance_configurations) { double('ActiveRecord::Relation') }

  describe '#get_available_configurations_in_target' do
    it 'returns available configurations without AgentGroupConfiguration' do
      allow(dummy_class).to receive(:fetch_configurations).and_return([config1, config2, config3])

      result = dummy_class.send(:get_available_configurations_in_target, [config1, config2, config3], config_set)

      expect(result).to contain_exactly(
        %w[ModuleA entity_1],
        %w[ModuleB entity_3],
        %w[AgentGroupConfiguration entity_2]
      )
    end
  end

  describe '#fetch_configurations' do
    it 'fetches configurations using a query' do
      allow_any_instance_of(Account).to receive(:instance_configurations).and_return(instance_configurations)
      expect(instance_configurations).to receive(:where).with("(module_type,entity_api_name,workspace_api_name) in (('ModuleA', 'entity_1', 'it:it'))")

      dummy_class.send(:fetch_configurations, [config1], account, workspace)
    end
  end

  describe '#query_to_search' do
    it 'returns a correct query string' do
      allow(dummy_class).to receive(:item_api_name).and_return('entity_1')

      result = dummy_class.send(:query_to_search, [config1], workspace)

      expect(result).to eq("('ModuleA', 'entity_1', 'it:it')")
    end
  end

  describe '#configuration_key' do
    it 'returns configuration key' do
      expect(dummy_class.send(:configuration_key, config1)).to eq("#{config1.module_type}|#{config1.entity_api_name}")
    end
  end

  describe '#workspace_api_name' do
    it 'returns workspace api name' do
      allow(config1).to receive(:workspace_api_name).and_return(Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).api_name)
      expect(dummy_class.send(:workspace_api_name, config1, workspace)).to eq(Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).api_name)
    end
  end

  describe '#item_api_name' do
    it 'returns item api name' do
      expect(dummy_class.send(:item_api_name, config2, workspace, :target)).to eq(config2.entity_api_name + '_' + workspace.api_name)
    end
  end
end
