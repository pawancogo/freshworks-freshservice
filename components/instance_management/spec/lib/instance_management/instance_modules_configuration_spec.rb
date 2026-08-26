# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe InstanceManagement::InstanceModulesConfiguration do

  before do
    stub_const('InstanceManagement::Constants::GLOBAL_CONFIGURATIONS', 'global_config')
    stub_const('InstanceManagement::Constants::LOCAL_CONFIGURATIONS', 'local_config')
    stub_const('InstanceManagement::Constants::FORMSERV_CONFIGURATIONS', 'formserv_config')
    stub_const('InstanceManagement::Constants::ONLY_REFERRED_CONFIGURATIONS', 'only_referred_config')
    stub_const('InstanceManagement::Constants::GLOBAL_MODULE_ORDER', 'global_order')
    stub_const('InstanceManagement::Constants::LOCAL_MODULE_ORDER', 'local_order')
    stub_const('InstanceManagement::Constants::CONFIGURATIONS', 'configurations')
    stub_const('InstanceManagement::Constants::ADMIN_HOME_ORDER', 'admin_home_order')
  end

  describe '.global_configurations' do
    subject { described_class.global_configurations }

    context 'when sandbox_sdk is true' do
      it 'fetches from cache' do
        allow_any_instance_of(Account).to receive(:er_sandbox_sdk?).and_return(true)
        allow(Cache::Memcache::InstanceModulesConfiguration).to receive(:global_configurations_from_cache).and_return('cached_global_config')
        expect(subject).to eq('cached_global_config')
      end
    end

    context 'when sandbox_sdk is false' do
      it 'fetches from constants' do
        allow(described_class).to receive(:fetch_configuration).with(:global_configurations, :GLOBAL_CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:GLOBAL_CONFIGURATIONS))
        expect(subject).to eq('global_config')
      end
    end
  end

  describe '.local_configurations' do
    subject { described_class.local_configurations }

    context 'when sandbox_sdk is true' do
      it 'fetches from cache' do
        allow_any_instance_of(Account).to receive(:er_sandbox_sdk?).and_return(true)
        allow(Cache::Memcache::InstanceModulesConfiguration).to receive(:local_configurations_from_cache).and_return('cached_local_config')
        expect(subject).to eq('cached_local_config')
      end
    end

    context 'when sandbox_sdk is false' do
      it 'fetches from constants' do
        allow(described_class).to receive(:fetch_configuration).with(:local_configurations, :LOCAL_CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:LOCAL_CONFIGURATIONS))
        expect(subject).to eq('local_config')
      end
    end
  end

  describe '.formserv_configurations' do
    subject { described_class.formserv_configurations }

    context 'when sandbox_sdk is true' do
      it 'fetches from cache' do
        allow_any_instance_of(Account).to receive(:er_sandbox_sdk?).and_return(true)
        allow(Cache::Memcache::InstanceModulesConfiguration).to receive(:formserv_configurations_from_cache).and_return('cached_formserv_config')
        expect(subject).to eq('cached_formserv_config')
      end
    end

    context 'when sandbox_sdk is false' do
      it 'fetches from constants' do
        allow(described_class).to receive(:fetch_configuration).with(:formserv_configurations, :FORMSERV_CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:FORMSERV_CONFIGURATIONS))
        expect(subject).to eq('formserv_config')
      end
    end
  end

  describe '.only_referred_configurations' do
    subject { described_class.only_referred_configurations }

    context 'when sandbox_sdk is true' do
      it 'fetches from cache' do
        allow_any_instance_of(Account).to receive(:er_sandbox_sdk?).and_return(true)
        allow(Cache::Memcache::InstanceModulesConfiguration).to receive(:only_referred_configurations_from_cache).and_return('cached_only_referred_config')
        expect(subject).to eq('cached_only_referred_config')
      end
    end

    context 'when sandbox_sdk is false' do
      it 'fetches from constants' do
        allow(described_class).to receive(:fetch_configuration).with(:only_referred_configurations, :ONLY_REFERRED_CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:ONLY_REFERRED_CONFIGURATIONS))
        expect(subject).to eq('only_referred_config')
      end
    end
  end

  describe '.global_module_order' do
    subject { described_class.global_module_order }

    context 'when sandbox_sdk is true' do
      it 'fetches from cache' do
        allow_any_instance_of(Account).to receive(:er_sandbox_sdk?).and_return(true)
        allow(Cache::Memcache::InstanceModulesConfiguration).to receive(:global_module_order_from_cache).and_return('cached_global_order')
        expect(subject).to eq('cached_global_order')
      end
    end

    context 'when sandbox_sdk is false' do
      it 'fetches from constants' do
        allow(described_class).to receive(:fetch_configuration).with(:global_module_order, :GLOBAL_MODULE_ORDER).and_return(InstanceManagement::Constants.const_get(:GLOBAL_MODULE_ORDER))
        expect(subject).to eq('global_order')
      end
    end
  end

  describe '.local_module_order' do
    subject { described_class.local_module_order }

    context 'when sandbox_sdk is true' do
      it 'fetches from cache' do
        allow_any_instance_of(Account).to receive(:er_sandbox_sdk?).and_return(true)
        allow(Cache::Memcache::InstanceModulesConfiguration).to receive(:local_module_order_from_cache).and_return('cached_local_order')
        expect(subject).to eq('cached_local_order')
      end
    end

    context 'when sandbox_sdk is false' do
      it 'fetches from constants' do
        allow(described_class).to receive(:fetch_configuration).with(:local_module_order, :LOCAL_MODULE_ORDER).and_return(InstanceManagement::Constants.const_get(:LOCAL_MODULE_ORDER))
        expect(subject).to eq('local_order')
      end
    end
  end

  describe '.instance_configurations' do
    subject { described_class.instance_configurations }

    context 'when sandbox_sdk is true' do
      it 'fetches from cache' do
        allow_any_instance_of(Account).to receive(:er_sandbox_sdk?).and_return(true)
        allow(Cache::Memcache::InstanceModulesConfiguration).to receive(:instance_configurations_from_cache).and_return('cached_configurations')
        expect(subject).to eq('cached_configurations')
      end
    end

    context 'when sandbox_sdk is false' do
      it 'fetches from constants' do
        allow(described_class).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
        expect(subject).to eq('configurations')
      end
    end
  end

  describe '.instance_admin_home_order' do
    subject { described_class.instance_admin_home_order }

    context 'when sandbox_sdk is true' do
      it 'fetches from cache' do
        allow_any_instance_of(Account).to receive(:er_sandbox_sdk?).and_return(true)
        allow(Cache::Memcache::InstanceModulesConfiguration).to receive(:instance_admin_home_order_from_cache).and_return('cached_admin_home_order')
        expect(subject).to eq('cached_admin_home_order')
      end
    end

    context 'when sandbox_sdk is false' do
      it 'fetches from constants' do
        allow(described_class).to receive(:fetch_configuration).with(:instance_admin_home_order, :ADMIN_HOME_ORDER).and_return(InstanceManagement::Constants.const_get(:ADMIN_HOME_ORDER))
        expect(subject).to eq('admin_home_order')
      end
    end
  end
end
