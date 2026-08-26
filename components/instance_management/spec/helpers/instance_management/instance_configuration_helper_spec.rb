# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::InstanceConfigurationHelper do
  let(:helper_class) { Class.new { include InstanceManagement::InstanceConfigurationHelper } }
  let(:instance) { helper_class.new }
  let(:global_configs) { InstanceManagement::Constants::GLOBAL_CONFIGURATIONS }
  let(:local_configs) { InstanceManagement::Constants::LOCAL_CONFIGURATIONS }
  let(:global_order) { InstanceManagement::Constants::GLOBAL_MODULE_ORDER }
  let(:local_order) { InstanceManagement::Constants::LOCAL_MODULE_ORDER }

  describe '#global_module_order' do
    it 'returns the correct module order for global configurations' do
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:global_configurations).and_return(global_configs)
      allow(instance).to receive(:module_order).with(global_configs).and_return(global_order)
      expect(instance.filtered_global_module_order).to eq(global_order)
    end
  end

  describe '#local_module_order' do
    it 'returns the correct module order for local configurations' do
      allow(InstanceManagement::InstanceModulesConfiguration).to receive(:local_configurations).and_return(local_configs)
      allow(instance).to receive(:module_order).with(InstanceManagement::InstanceModulesConfiguration.local_configurations).and_return(local_order)
      expect(instance.filtered_local_module_order).to eq(local_order)
    end
  end

  describe '#module_order' do
    let(:configurations) do
      {
        'Module1' => { flags_required: ['flag1'] },
        'Module2' => {},
        'Module3' => { flags_required: ['flag2'] }
      }
    end

    it 'returns the correct module order when no modules should be skipped' do
      allow(instance).to receive(:should_skip_module?).and_return(false)
      expect(instance.module_order(global_configs)).to eq(global_configs)
    end

    it 'skips modules that should be skipped' do
      allow(instance).to receive(:should_skip_module?).with(configurations['Module1']).and_return(true)
      allow(instance).to receive(:should_skip_module?).with(configurations['Module2']).and_return(false)
      allow(instance).to receive(:should_skip_module?).with(configurations['Module3']).and_return(true)
      expect(instance.module_order(configurations)).to eq(configurations.except('Module1', 'Module3'))
    end
  end

  describe '#should_skip_module?' do
    context 'when flags_required is present and flags are not enabled' do
      it 'returns true' do
        config_meta = { flags_required: ['flag1'] }
        allow(instance).to receive(:flags_enabled?).with(['flag1']).and_return(false)
        expect(instance.should_skip_module?(config_meta)).to be_truthy
      end
    end

    context 'when flags_required is present and flags are enabled' do
      it 'returns false' do
        config_meta = { flags_required: ['flag1'] }
        allow(instance).to receive(:flags_enabled?).with(['flag1']).and_return(true)
        expect(instance.should_skip_module?(config_meta)).to be_falsey
      end
    end

    context 'when flags_required is not present' do
      it 'returns false' do
        config_meta = {}
        expect(instance.should_skip_module?(config_meta)).to be_falsey
      end
    end
  end
end
