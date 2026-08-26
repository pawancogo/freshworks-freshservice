# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe InstanceManagement::Core::Helpers::ConfigSetHelper, type: :unit, instance_management: true do
  # Create a test class that includes the helper module
  let(:test_class) do
    Class.new do
      include InstanceManagement::Core::Helpers::ConfigSetHelper

      attr_accessor :config_set

      def initialize(config_set)
        @config_set = config_set
      end
    end
  end

  let(:account) { double('Account', id: 123, instance_configurations: instance_configurations_relation) }
  let(:config_set) do
    double(
      'ConfigSet',
      id: 1,
      config_set_items: config_set_items_relation,
      source_account: account
    )
  end
  let(:config_set_items_relation) { double('ConfigSetItemsRelation') }
  let(:instance_configurations_relation) { double('InstanceConfigurationsRelation') }
  let(:helper_instance) { test_class.new(config_set) }

  before do
    stub_const('InstanceManagement::InternalInstanceConfig::Constants::DEPENDENT_REFERENCE_MODULES', {
      TicketEventWorkflowConfiguration: %w[D42DeviceConfiguration D42AssetConfiguration],
      ChangeEventWorkflowConfiguration: ['D42DeviceConfiguration']
    })
  end

  describe '#dependent_reference_module_types' do
    it 'returns keys from DEPENDENT_REFERENCE_MODULES as strings' do
      result = helper_instance.dependent_reference_module_types
      expect(result).to include('TicketEventWorkflowConfiguration', 'ChangeEventWorkflowConfiguration')
      expect(result).to all(be_a(String))
    end

    it 'returns empty array when DEPENDENT_REFERENCE_MODULES is empty' do
      stub_const('InstanceManagement::InternalInstanceConfig::Constants::DEPENDENT_REFERENCE_MODULES', {})
      result = helper_instance.dependent_reference_module_types
      expect(result).to eq([])
    end
  end

  describe '#fetch_initial_config_set_items' do
    let(:module_types) { ['TicketEventWorkflowConfiguration'] }
    let(:config_items) { double('ConfigItems', count: 5) }

    before do
      allow(config_set_items_relation).to receive(:where).with(module_type: module_types).and_return(config_items)
    end

    it 'fetches config set items for given module types' do
      expect(config_set_items_relation).to receive(:where).with(module_type: module_types)
      helper_instance.fetch_initial_config_set_items(module_types)
    end

    it 'logs the count of items found' do
      expect(Rails.logger).to receive(:info).with(/Found 5 initial config set items/)
      helper_instance.fetch_initial_config_set_items(module_types)
    end

    it 'returns the config set items' do
      result = helper_instance.fetch_initial_config_set_items(module_types)
      expect(result).to eq(config_items)
    end
  end

  describe '#build_existing_items_set' do
    let(:existing_items) do
      [
        %w[workspace_1 ModuleType1 entity_1],
        %w[workspace_2 ModuleType2 entity_2]
      ]
    end

    before do
      allow(config_set_items_relation).to receive(:pluck)
        .with(:workspace_api_name, :module_type, :entity_api_name)
        .and_return(existing_items)
    end

    it 'builds a set of config keys' do
      result = helper_instance.build_existing_items_set
      expect(result).to be_a(Set)
      expect(result).to include('workspace_1|ModuleType1|entity_1', 'workspace_2|ModuleType2|entity_2')
    end

    it 'returns empty set when no items exist' do
      allow(config_set_items_relation).to receive(:pluck).and_return([])
      result = helper_instance.build_existing_items_set
      expect(result).to be_a(Set)
      expect(result).to be_empty
    end
  end

  describe '#group_config_set_items' do
    let(:csi1) { double('CSI1', workspace_api_name: 'ws1', module_type: 'Type1', entity_api_name: 'entity1') }
    let(:csi2) { double('CSI2', workspace_api_name: 'ws1', module_type: 'Type1', entity_api_name: 'entity2') }
    let(:csi3) { double('CSI3', workspace_api_name: 'ws2', module_type: 'Type2', entity_api_name: 'entity3') }
    let(:config_set_items) { [csi1, csi2, csi3] }

    it 'groups items by workspace_api_name and module_type' do
      result = helper_instance.group_config_set_items(config_set_items)

      expect(result.keys).to include(%w[ws1 Type1], %w[ws2 Type2])
      expect(result[%w[ws1 Type1]]).to include(csi1, csi2)
      expect(result[%w[ws2 Type2]]).to include(csi3)
    end

    it 'returns empty hash for empty input' do
      result = helper_instance.group_config_set_items([])
      expect(result).to eq({})
    end
  end

  describe '#bulk_fetch_configurations_by_groups' do
    let(:csi1) { double('CSI1', entity_api_name: 'entity1') }
    let(:csi2) { double('CSI2', entity_api_name: 'entity2') }
    let(:grouped_items) do
      {
        %w[workspace_1 ModuleType1] => [csi1, csi2]
      }
    end
    let(:configs) { [double('Config1'), double('Config2')] }

    before do
      allow(instance_configurations_relation).to receive(:where).and_return(double(to_a: configs))
    end

    it 'fetches configurations for each group' do
      expect(instance_configurations_relation).to receive(:where).with({
        workspace_api_name: 'workspace_1',
        module_type: 'ModuleType1',
        entity_api_name: %w[entity1 entity2]
      })

      helper_instance.bulk_fetch_configurations_by_groups(grouped_items)
    end

    it 'returns all configurations in a flat array' do
      result = helper_instance.bulk_fetch_configurations_by_groups(grouped_items)
      expect(result).to eq(configs)
    end

    it 'handles multiple groups' do
      csi3 = double('CSI3', entity_api_name: 'entity3')
      grouped_items[%w[workspace_2 ModuleType2]] = [csi3]

      expect(instance_configurations_relation).to receive(:where).twice.and_return(double(to_a: [configs[0]]))

      result = helper_instance.bulk_fetch_configurations_by_groups(grouped_items)
      expect(result.length).to eq(2)
    end
  end

  describe '#build_config_key' do
    it 'builds key with pipe separator' do
      result = helper_instance.build_config_key('workspace_1', 'ModuleType', 'entity_1')
      expect(result).to eq('workspace_1|ModuleType|entity_1')
    end

    it 'handles nil values' do
      result = helper_instance.build_config_key(nil, 'ModuleType', nil)
      expect(result).to eq('|ModuleType|')
    end
  end

  describe '#build_config_key_from_config' do
    let(:config) do
      double(
        'Config',
        workspace_api_name: 'workspace_1',
        module_type: 'ModuleType',
        entity_api_name: 'entity_1'
      )
    end

    it 'builds key from config object' do
      result = helper_instance.build_config_key_from_config(config)
      expect(result).to eq('workspace_1|ModuleType|entity_1')
    end
  end

  describe '#skip_processed_config?' do
    let(:config) do
      double(
        'Config',
        workspace_api_name: 'ws1',
        module_type: 'Type1',
        entity_api_name: 'entity1'
      )
    end
    let(:processed_configs) { Set.new(['ws1|Type1|entity1']) }

    it 'returns true if config is in processed set' do
      result = helper_instance.skip_processed_config?(config, processed_configs)
      expect(result).to be true
    end

    it 'returns false if config is not in processed set' do
      result = helper_instance.skip_processed_config?(config, Set.new)
      expect(result).to be false
    end
  end

  describe '#get_dependent_reference_types' do
    let(:config) { double('Config', module_type: 'TicketEventWorkflowConfiguration') }

    it 'returns dependent reference types for the module' do
      result = helper_instance.get_dependent_reference_types(config)
      expect(result).to eq(%w[D42DeviceConfiguration D42AssetConfiguration])
    end

    it 'returns nil for module without dependencies' do
      config = double('Config', module_type: 'UnknownModule')
      result = helper_instance.get_dependent_reference_types(config)
      expect(result).to be_nil
    end
  end

  describe '#fetch_dependent_references' do
    let(:config) { double('Config', dependent_configurations: dependent_configs_relation) }
    let(:dependent_reference_types) { ['D42DeviceConfiguration'] }
    let(:dependent_configs_relation) { double('DependentConfigsRelation') }
    let(:dependent_configs) { [double('DepConfig1'), double('DepConfig2')] }

    before do
      allow(dependent_configs_relation).to receive(:where).and_return(double(includes: dependent_configs))
    end

    it 'fetches dependent configurations with workspace included' do
      expect(dependent_configs_relation).to receive(:where).with(module_type: dependent_reference_types)
      helper_instance.fetch_dependent_references(config, dependent_reference_types)
    end

    it 'returns the dependent configurations' do
      result = helper_instance.fetch_dependent_references(config, dependent_reference_types)
      expect(result).to eq(dependent_configs)
    end
  end

  describe '#build_config_set_item_attributes' do
    let(:dependent_config) do
      double(
        'DependentConfig',
        account_id: 456,
        workspace_api_name: 'workspace_1',
        entity_id: 789,
        entity_api_name: 'entity_1',
        entity_type: 'Device',
        module_type: 'D42DeviceConfiguration',
        title: 'Test Device'
      )
    end

    before do
      stub_const('InstanceManagement::ConfigSetItem', double(statuses: { not_processed: 0 }))
    end

    it 'builds attributes hash with all required fields' do
      result = helper_instance.build_config_set_item_attributes(dependent_config)

      expect(result).to include(
        account_id: 456,
        workspace_api_name: 'workspace_1',
        config_set_id: 1,
        entity_id: 789,
        entity_api_name: 'entity_1',
        entity_type: 'Device',
        module_type: 'D42DeviceConfiguration',
        title: 'Test Device',
        status: 0
      )
    end

    it 'uses config_set id from the instance' do
      result = helper_instance.build_config_set_item_attributes(dependent_config)
      expect(result[:config_set_id]).to eq(config_set.id)
    end
  end

  describe '#bulk_insert_config_set_items' do
    let(:config) { double('Config', entity_api_name: 'test_entity') }
    let(:config_set_item_class) { double('ConfigSetItem') }

    before do
      stub_const('InstanceManagement::ConfigSetItem', config_set_item_class)
    end

    context 'when dependent_config_set_items is blank' do
      it 'returns 0 for empty array' do
        result = helper_instance.bulk_insert_config_set_items([], config)
        expect(result).to eq(0)
      end

      it 'returns 0 for nil' do
        result = helper_instance.bulk_insert_config_set_items(nil, config)
        expect(result).to eq(0)
      end

      it 'does not call insert_all' do
        expect(config_set_item_class).not_to receive(:insert_all)
        helper_instance.bulk_insert_config_set_items([], config)
      end
    end

    context 'when dependent_config_set_items is present' do
      let(:items) do
        [
          { entity_id: 1, entity_api_name: 'entity1' },
          { entity_id: 2, entity_api_name: 'entity2' }
        ]
      end

      it 'logs the number of items being created' do
        allow(config_set_item_class).to receive(:insert_all)
        expect(Rails.logger).to receive(:info).with(/Creating 2 config set items/)
        helper_instance.bulk_insert_config_set_items(items, config)
      end

      it 'calls insert_all with the items' do
        expect(config_set_item_class).to receive(:insert_all).with(items)
        helper_instance.bulk_insert_config_set_items(items, config)
      end

      it 'returns the count of items' do
        allow(config_set_item_class).to receive(:insert_all)
        result = helper_instance.bulk_insert_config_set_items(items, config)
        expect(result).to eq(2)
      end
    end
  end

  describe '#process_dependent_references' do
    let(:dependent_config1) do
      double(
        'DepConfig1',
        workspace_api_name: 'ws1',
        module_type: 'Type1',
        entity_api_name: 'entity1',
        account_id: 123,
        entity_id: 1,
        entity_type: 'Device',
        title: 'Device 1'
      )
    end
    let(:dependent_config2) do
      double(
        'DepConfig2',
        workspace_api_name: 'ws2',
        module_type: 'Type2',
        entity_api_name: 'entity2',
        account_id: 123,
        entity_id: 2,
        entity_type: 'Asset',
        title: 'Asset 1'
      )
    end
    let(:dependent_references) { [dependent_config1, dependent_config2] }
    let(:processing_queue) { [] }
    let(:existing_items_set) { Set.new }

    before do
      stub_const('InstanceManagement::ConfigSetItem', double(statuses: { not_processed: 0 }))
    end

    it 'processes all dependent references' do
      result = helper_instance.process_dependent_references(
        dependent_references,
        processing_queue,
        existing_items_set
      )

      expect(result.length).to eq(2)
    end

    it 'adds items to processing queue' do
      helper_instance.process_dependent_references(
        dependent_references,
        processing_queue,
        existing_items_set
      )

      expect(processing_queue).to include(dependent_config1, dependent_config2)
    end

    it 'adds items to existing_items_set' do
      helper_instance.process_dependent_references(
        dependent_references,
        processing_queue,
        existing_items_set
      )

      expect(existing_items_set).to include('ws1|Type1|entity1', 'ws2|Type2|entity2')
    end

    it 'skips items already in existing_items_set' do
      existing_items_set.add('ws1|Type1|entity1')

      result = helper_instance.process_dependent_references(
        dependent_references,
        processing_queue,
        existing_items_set
      )

      expect(result.length).to eq(1)
      expect(result.first[:entity_api_name]).to eq('entity2')
    end

    it 'returns array of config set item attributes' do
      result = helper_instance.process_dependent_references(
        dependent_references,
        processing_queue,
        existing_items_set
      )

      expect(result).to all(be_a(Hash))
      expect(result.first).to include(:entity_api_name, :module_type, :entity_id)
    end
  end

  describe '#process_single_configuration' do
    let(:config) do
      double(
        'Config',
        module_type: 'TicketEventWorkflowConfiguration',
        entity_api_name: 'workflow_1',
        dependent_configurations: dependent_configs_relation
      )
    end
    let(:dependent_configs_relation) { double('DependentConfigsRelation') }
    let(:processing_queue) { [] }
    let(:existing_items_set) { Set.new }

    before do
      stub_const('InstanceManagement::ConfigSetItem', double(statuses: { not_processed: 0 }))
    end

    context 'when dependent_reference_types is blank' do
      before do
        stub_const('InstanceManagement::InternalInstanceConfig::Constants::DEPENDENT_REFERENCE_MODULES', {})
      end

      it 'returns 0' do
        result = helper_instance.process_single_configuration(config, processing_queue, existing_items_set)
        expect(result).to eq(0)
      end
    end

    context 'when dependent_references is blank' do
      before do
        allow(dependent_configs_relation).to receive(:where).and_return(double(includes: []))
        allow(config).to receive(:dependent_configurations).and_return(dependent_configs_relation)
      end

      it 'returns 0' do
        result = helper_instance.process_single_configuration(config, processing_queue, existing_items_set)
        expect(result).to eq(0)
      end
    end

    context 'when processing succeeds' do
      let(:dependent_config) do
        double(
          'DepConfig',
          workspace_api_name: 'ws1',
          module_type: 'D42DeviceConfiguration',
          entity_api_name: 'device1',
          account_id: 123,
          entity_id: 1,
          entity_type: 'Device',
          title: 'Device'
        )
      end
      let(:dependent_configs) { [dependent_config] }

      before do
        allow(dependent_configs_relation).to receive(:where).and_return(double(includes: dependent_configs))
        allow(config).to receive(:dependent_configurations).and_return(dependent_configs_relation)
        allow(InstanceManagement::ConfigSetItem).to receive(:insert_all)
      end

      it 'returns count of created items' do
        result = helper_instance.process_single_configuration(config, processing_queue, existing_items_set)
        expect(result).to eq(1)
      end
    end
  end

  describe '#process_dependency_queue' do
    let(:config1) do
      double(
        'Config1',
        workspace_api_name: 'ws1',
        module_type: 'TicketEventWorkflowConfiguration',
        entity_api_name: 'workflow1',
        dependent_configurations: double(where: double(includes: []))
      )
    end
    let(:config2) do
      double(
        'Config2',
        workspace_api_name: 'ws2',
        module_type: 'ChangeEventWorkflowConfiguration',
        entity_api_name: 'workflow2',
        dependent_configurations: double(where: double(includes: []))
      )
    end
    let(:processing_queue) { [config1, config2] }
    let(:existing_items_set) { Set.new }

    before do
      stub_const('InstanceManagement::ConfigSetItem', double(statuses: { not_processed: 0 }))
    end

    it 'processes all items in the queue' do
      helper_instance.process_dependency_queue(processing_queue, existing_items_set)
      expect(processing_queue).to be_empty
    end

    it 'skips already processed configs' do
      # First run
      helper_instance.process_dependency_queue([config1], existing_items_set)

      # Second run with same config
      queue = [config1]
      result = helper_instance.process_dependency_queue(queue, existing_items_set)

      # Should skip processing
      expect(result).to eq(0)
    end

    it 'calls skip_processed_config? and skips when true' do
      queue = [config1, config2]
      allow(helper_instance).to receive(:skip_processed_config?).and_return(true, false)
      allow(helper_instance).to receive(:build_config_key_from_config).and_return('key1', 'key2')
      allow(helper_instance).to receive(:process_single_configuration).and_return(0)

      helper_instance.process_dependency_queue(queue, existing_items_set)

      # Only one config should be processed (the one where skip_processed_config? returned false)
      expect(helper_instance).to have_received(:process_single_configuration).once
    end

    it 'returns total count of created items' do
      allow(helper_instance).to receive(:process_single_configuration).and_return(2, 3)
      result = helper_instance.process_dependency_queue(processing_queue, existing_items_set)
      expect(result).to eq(5)
    end

    it 'marks configs as processed' do
      helper_instance.process_dependency_queue(processing_queue, existing_items_set)

      # Try to process again
      result = helper_instance.process_dependency_queue([config1, config2], existing_items_set)
      expect(result).to eq(0) # All already processed
    end

    it 'processes queue items sequentially using shift' do
      queue = [config1, config2]
      allow(helper_instance).to receive(:skip_processed_config?).and_return(false)
      allow(helper_instance).to receive(:process_single_configuration).and_return(0)

      # Track the order of configs being processed
      processed_configs = []
      allow(helper_instance).to receive(:build_config_key_from_config) do |config|
        processed_configs << config
        "#{config.workspace_api_name}|#{config.module_type}|#{config.entity_api_name}"
      end

      helper_instance.process_dependency_queue(queue, existing_items_set)

      # Verify queue is empty (all items were shifted)
      expect(queue).to be_empty
      # Verify both configs were processed
      expect(processed_configs).to include(config1, config2)
    end

    it 'continues processing while queue has items' do
      queue = [config1, config2]
      call_count = 0

      allow(helper_instance).to receive(:skip_processed_config?).and_return(false)
      allow(helper_instance).to receive(:build_config_key_from_config).and_return('key1', 'key2')
      allow(helper_instance).to receive(:process_single_configuration) do
        call_count += 1
        0
      end

      helper_instance.process_dependency_queue(queue, existing_items_set)

      # Verify process_single_configuration was called once per queue item
      expect(call_count).to eq(2)
      # Verify the queue was fully drained
      expect(queue).to be_empty
    end
  end

  describe '#initialize_processing_queue' do
    let(:csi1) { double('CSI1', workspace_api_name: 'ws1', module_type: 'Type1', entity_api_name: 'entity1') }
    let(:config_set_items) { [csi1] }
    let(:configurations) { [double('Config1')] }

    before do
      allow(helper_instance).to receive(:group_config_set_items).and_return({ %w[ws1 Type1] => [csi1] })
      allow(helper_instance).to receive(:bulk_fetch_configurations_by_groups).and_return(configurations)
    end

    it 'groups config set items' do
      expect(helper_instance).to receive(:group_config_set_items).with(config_set_items)
      helper_instance.initialize_processing_queue(config_set_items)
    end

    it 'bulk fetches configurations' do
      expect(helper_instance).to receive(:bulk_fetch_configurations_by_groups)
      helper_instance.initialize_processing_queue(config_set_items)
    end

    it 'logs the queue initialization' do
      expect(Rails.logger).to receive(:info).with(/Initialized queue with 1 configurations/)
      helper_instance.initialize_processing_queue(config_set_items)
    end

    it 'returns the configurations' do
      result = helper_instance.initialize_processing_queue(config_set_items)
      expect(result).to eq(configurations)
    end
  end

  describe '#create_csi_for_remote_dependency' do
    let(:module_types) { ['TicketEventWorkflowConfiguration'] }
    let(:config_items) { [double('CSI1')] }

    before do
      allow(helper_instance).to receive(:dependent_reference_module_types).and_return(module_types)
      allow(helper_instance).to receive(:fetch_initial_config_set_items).and_return(config_items)
      allow(helper_instance).to receive(:build_existing_items_set).and_return(Set.new)
      allow(helper_instance).to receive(:initialize_processing_queue).and_return([])
      allow(helper_instance).to receive(:process_dependency_queue).and_return(5)
    end

    it 'fetches dependent reference module types' do
      expect(helper_instance).to receive(:dependent_reference_module_types)
      helper_instance.create_csi_for_remote_dependency
    end

    context 'when module_types is blank' do
      before do
        allow(helper_instance).to receive(:dependent_reference_module_types).and_return([])
      end

      it 'returns early without processing' do
        expect(helper_instance).not_to receive(:fetch_initial_config_set_items)
        helper_instance.create_csi_for_remote_dependency
      end
    end

    context 'when initial_config_set_items is blank' do
      before do
        allow(helper_instance).to receive(:fetch_initial_config_set_items).and_return([])
      end

      it 'returns early without processing' do
        expect(helper_instance).not_to receive(:build_existing_items_set)
        helper_instance.create_csi_for_remote_dependency
      end
    end

    context 'when processing succeeds' do
      it 'builds existing items set' do
        expect(helper_instance).to receive(:build_existing_items_set)
        helper_instance.create_csi_for_remote_dependency
      end

      it 'initializes processing queue' do
        expect(helper_instance).to receive(:initialize_processing_queue)
        helper_instance.create_csi_for_remote_dependency
      end

      it 'processes dependency queue' do
        expect(helper_instance).to receive(:process_dependency_queue)
        helper_instance.create_csi_for_remote_dependency
      end

      it 'logs completion message' do
        expect(Rails.logger).to receive(:info).with(/Completed dependency processing. Total config set items created: 5/)
        helper_instance.create_csi_for_remote_dependency
      end
    end
  end
end
