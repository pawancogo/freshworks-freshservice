# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::VaTestingConfiguration::Gchat, type: :unit do
  let(:testing_group) { { users: [1, 2], channel_id: 'ch-100', channel_name: 'test-channel', start_date: '2026-01-01' } }
  let(:config) { { testing_mode: true, testing_group: testing_group } }
  let(:params) { {} }
  let(:instance) { described_class.new(:gchat, config, params) }

  let(:testing_config_service) { double('TestingConfigService', disable_testing_mode: true, set_activation_reminder: true, set_users_to_cache: true) }
  let(:testing_user_manager) { double('TestingUserManager', call: true) }
  let(:testing_channel_manager) { double('TestingChannelManager', call: testing_group) }

  before do
    allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
    allow(ServiceBot::Gchat::TestingUserManager).to receive(:new).and_return(testing_user_manager)
    allow(ServiceBot::Gchat::TestingChannelManager).to receive(:new).and_return(testing_channel_manager)
    allow(SidekiqWorker).to receive(:enqueue)
  end

  describe '#initialize' do
    it 'normalizes platform to lowercase string' do
      inst = described_class.new('GCHAT', config, params)
      expect(inst.instance_variable_get(:@platform)).to eq('gchat')
    end

    it 'accepts symbol platform' do
      expect(instance.instance_variable_get(:@platform)).to eq('gchat')
    end

    it 'stores config with indifferent access' do
      expect(instance.instance_variable_get(:@config)).to be_a(ActiveSupport::HashWithIndifferentAccess)
    end

    it 'defaults params to empty hash when nil' do
      inst = described_class.new(:gchat, config, nil)
      expect(inst.instance_variable_get(:@params)).to eq({})
    end

    it 'stores initial testing group data' do
      expect(instance.instance_variable_get(:@testing_group)).to be_a(Hash)
    end

    it 'stores workspace_id from params' do
      inst = described_class.new(:gchat, config, { workspace_id: 'ws-1' })
      expect(inst.instance_variable_get(:@workspace_id)).to eq('ws-1')
    end
  end

  describe '#call' do
    context 'when testing_mode is disabled in config' do
      let(:config) { { testing_mode: false, testing_group: {} } }

      it 'returns config unchanged' do
        result = instance.call
        expect(result[:testing_mode]).to be false
      end

      it 'does not call update_testing_group' do
        expect(instance).not_to receive(:update_testing_group)
        instance.call
      end
    end

    context 'when testing_mode is enabled and params disables it' do
      let(:params) { { testing_mode: false } }

      it 'disables testing mode via testing_config_service' do
        expect(testing_config_service).to receive(:disable_testing_mode)
        instance.call
      end

      it 'sets testing_mode to false in config' do
        result = instance.call
        expect(result[:testing_mode]).to be false
      end

      it 'merges end_date into testing_group' do
        result = instance.call
        expect(result[:testing_group][:end_date]).to be_within(2.seconds).of(Time.now.utc)
      end
    end

    context 'when testing_mode is enabled and params does not disable it' do
      let(:params) { { testing_group: { users: [1, 2, 3] } } }

      it 'calls update_testing_group and returns config' do
        expect(instance).to receive(:update_testing_group).and_call_original
        result = instance.call
        expect(result[:testing_mode]).to be true
      end
    end
  end

  describe '#update_testing_group' do
    let(:params) { { testing_group: { users: [1, 2, 3] } } }

    it 'calls config_update_users' do
      expect(instance).to receive(:config_update_users).and_call_original
      instance.update_testing_group
    end

    it 'calls update_channel_config' do
      expect(instance).to receive(:update_channel_config).and_call_original
      instance.update_testing_group
    end

    it 'calls update_testing_group_in_config' do
      expect(instance).to receive(:update_testing_group_in_config).and_call_original
      instance.update_testing_group
    end

    context 'when there are new users (notify_users? is true)' do
      let(:params) { { testing_group: { users: [1, 2, 3, 99] } } }

      it 'sends notifications' do
        expect(SidekiqWorker).to receive(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          hash_including(:users, :platform)
        )
        instance.update_testing_group
      end
    end

    context 'when there are no new users and channel not updated' do
      let(:params) { { testing_group: { users: [1, 2] } } }

      it 'does not send notifications' do
        expect(SidekiqWorker).not_to receive(:enqueue)
        instance.update_testing_group
      end
    end
  end

  describe '#config_update_users' do
    context 'when users_from_params is empty' do
      let(:params) { { testing_group: { users: [] } } }

      it 'does not call update_users or testing_user_manager' do
        expect(testing_user_manager).not_to receive(:call)
        instance.config_update_users
      end
    end

    context 'when users_from_params is present' do
      let(:params) { { testing_group: { users: [1, 2, 5] } } }

      it 'calls update_users and testing_user_manager' do
        expect(testing_config_service).to receive(:set_users_to_cache)
        expect(testing_user_manager).to receive(:call)
        instance.config_update_users
      end
    end
  end

  describe '#testing_user_manager' do
    let(:params) { { testing_group: { users: [1, 2, 99] } } }

    it 'creates TestingUserManager with channel_id and new_users' do
      expect(ServiceBot::Gchat::TestingUserManager).to receive(:new).with('ch-100', [99])
      instance.testing_user_manager
    end

    it 'memoizes the instance' do
      instance.testing_user_manager
      instance.testing_user_manager
      expect(ServiceBot::Gchat::TestingUserManager).to have_received(:new).once
    end
  end

  describe '#testing_channel_manager' do
    it 'creates TestingChannelManager with params and testing_group' do
      expect(ServiceBot::Gchat::TestingChannelManager).to receive(:new).with(
        instance.instance_variable_get(:@params),
        instance.instance_variable_get(:@testing_group)
      )
      instance.testing_channel_manager
    end

    it 'memoizes the instance' do
      instance.testing_channel_manager
      instance.testing_channel_manager
      expect(ServiceBot::Gchat::TestingChannelManager).to have_received(:new).once
    end
  end
end
