# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe ServiceBot::AiAgent::TestingConfiguration::BaseTestingConfiguration, type: :unit do
  let(:account) { Account.current }
  let(:ai_agent) { create_ai_agent }
  let(:user) { create_dummy_customer }
  let(:testing_config_service) { instance_double(ServiceBot::AiAgent::Services::TestingConfigService) }

  let(:mapping) do
    build_ai_agent_channel_mapping(
      ai_agent_id: ai_agent.id,
      channel: :support_portal,
      channel_instance_id: '29'
    )
  end

  let(:params) { { testing_mode: true, testing_group: { users: [user.id] } } }

  let(:config) do
    described_class.new(mapping: mapping, ai_agent: ai_agent, params: params)
  end

  before do
    account.make_current
    User.current = user
    allow(config).to receive(:channel_type).and_return('support_portal')
    allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
    allow(testing_config_service).to receive(:clear_cache)
    allow(testing_config_service).to receive(:disable_testing_mode)
    allow(testing_config_service).to receive(:set_activation_reminder)
    allow(SidekiqWorker).to receive(:enqueue)
  end

  describe '#initialize' do
    it 'sets account from Account.current' do
      expect(config.instance_variable_get(:@account)).to eq(account)
    end

    it 'sets mapping' do
      expect(config.instance_variable_get(:@mapping)).to eq(mapping)
    end

    it 'sets ai_agent' do
      expect(config.instance_variable_get(:@ai_agent)).to eq(ai_agent)
    end

    it 'sets params with indifferent access' do
      expect(config.instance_variable_get(:@params)).to be_a(HashWithIndifferentAccess)
    end

    context 'with nil params' do
      let(:params) { nil }

      it 'handles nil params gracefully' do
        expect(config.instance_variable_get(:@params)).to eq({}.with_indifferent_access)
      end
    end
  end

  describe '#call' do
    context 'when testing_mode is disabled in params' do
      let(:params) { { testing_mode: false } }

      before do
        mapping.testing_mode = true
      end

      it 'sets testing_mode to false on mapping' do
        config.call
        expect(mapping.testing_mode).to be false
      end

      it 'returns mapping' do
        expect(config.call).to eq(mapping)
      end
    end

    context 'when testing_mode is being activated' do
      let(:params) { { testing_mode: true, testing_group: { users: [user.id] } } }

      before do
        mapping.testing_mode = false
      end

      it 'updates start_date' do
        config.call
        expect(mapping.testing_group[:start_date]).to be_present
      end

      it 'schedules activation reminder' do
        expect(testing_config_service).to receive(:set_activation_reminder)
        config.call
      end

      it 'updates testing_mode' do
        config.call
        expect(mapping.testing_mode).to be true
      end

      it 'updates users in testing_group' do
        config.call
        tg = mapping.testing_group&.with_indifferent_access
        expect(tg[:users]).to eq([user.id])
      end

      it 'clears testing config cache after updating users' do
        expect(testing_config_service).to receive(:clear_cache)
        config.call
      end
    end

    context 'when testing_mode is already enabled' do
      let(:params) { { testing_mode: true, testing_group: { users: [user.id] } } }

      before do
        mapping.testing_mode = true
        mapping.testing_group = { users: [] }
      end

      it 'does not update start_date' do
        config.call
        expect(mapping.testing_group[:start_date]).to be_nil
      end

      it 'does not schedule activation reminder' do
        expect(testing_config_service).not_to receive(:set_activation_reminder)
        config.call
      end

      it 'updates testing_group' do
        config.call
        expect(mapping.testing_group[:users]).to eq([user.id])
      end
    end

    context 'when testing_mode is not in params' do
      let(:params) { {} }

      before do
        mapping.testing_mode = false
      end

      it 'does not update testing_mode' do
        config.call
        expect(mapping.testing_mode).to be false
      end

      it 'does not update testing_group users' do
        expect(testing_config_service).not_to receive(:clear_cache)
        config.call
        tg = mapping.testing_group
        if tg.present?
          tg = tg.with_indifferent_access
          expect(tg[:users]).to be_nil
        end
      end
    end
  end

  describe '#channel_type' do
    it 'raises NotImplementedError' do
      base_instance = described_class.new(mapping: mapping, ai_agent: ai_agent, params: params)
      expect { base_instance.send(:channel_type) }.to raise_error(NotImplementedError)
    end
  end

  describe '#update_testing_group' do
    let(:params) { { testing_mode: true, testing_group: { users: [user.id] } } }

    it 'updates users' do
      expect(config).to receive(:update_users)
      config.send(:update_testing_group)
    end

    it 'sends notifications and adds users to channel when needed' do
      allow(config).to receive(:send_notification?).and_return(true)
      allow(config).to receive(:channel_users_to_add).and_return([user.id])
      expect(config).to receive(:add_users_to_channel)
      expect(config).to receive(:send_notifications_to).with([user.id])
      config.send(:update_testing_group)
    end

    it 'does not send notifications nor add to channel when not needed' do
      allow(config).to receive(:send_notification?).and_return(false)
      expect(config).not_to receive(:add_users_to_channel)
      expect(config).not_to receive(:send_notifications_to)
      config.send(:update_testing_group)
    end
  end

  describe '#send_notification?' do
    context 'when channel_users_to_add is non-empty' do
      before do
        allow(config).to receive(:channel_users_to_add).and_return([user.id])
        config.instance_variable_set(:@first_time_activation, false)
      end

      it 'returns true' do
        expect(config.send(:send_notification?)).to be true
      end
    end

    context 'when first_time_activation is cached as true' do
      before do
        allow(config).to receive(:channel_users_to_add).and_return([])
        config.instance_variable_set(:@first_time_activation, true)
      end

      it 'returns true' do
        expect(config.send(:send_notification?)).to be true
      end
    end

    context 'when no users to add and first_time_activation is cached as false' do
      before do
        allow(config).to receive(:channel_users_to_add).and_return([])
        config.instance_variable_set(:@first_time_activation, false)
      end

      it 'returns false' do
        expect(config.send(:send_notification?)).to be false
      end
    end
  end

  describe '#capture_user_snapshot' do
    let(:params) { { testing_mode: true, testing_group: { users: [1, 2, 3] } } }

    it 'records incoming params and existing mapping users before mutation' do
      mapping.testing_group = { users: [1] }
      snapshot = config.send(:capture_user_snapshot)
      expect(snapshot).to eq(incoming: [1, 2, 3], added: [2, 3], existing: [1])
    end

    it 'returns empty :existing when mapping has no users yet' do
      mapping.testing_group = nil
      snapshot = config.send(:capture_user_snapshot)
      expect(snapshot[:existing]).to eq([])
      expect(snapshot[:added]).to eq([1, 2, 3])
    end
  end

  describe '#channel_users_to_add' do
    let(:params) { { testing_mode: true, testing_group: { users: [1, 2, 3] } } }

    before do
      mapping.testing_group = { users: [1] }
      config.instance_variable_set(:@users_snapshot, config.send(:capture_user_snapshot))
    end

    it 'returns the full incoming list during first-time activation' do
      config.instance_variable_set(:@first_time_activation, true)
      expect(config.send(:channel_users_to_add)).to eq([1, 2, 3])
    end

    it 'returns only newly added users on subsequent updates' do
      config.instance_variable_set(:@first_time_activation, false)
      expect(config.send(:channel_users_to_add)).to eq([2, 3])
    end

    it 'returns [] when no snapshot was captured' do
      config.instance_variable_set(:@users_snapshot, nil)
      expect(config.send(:channel_users_to_add)).to eq([])
    end
  end

  describe '#send_notifications_to' do
    it 'enqueues VaTestingUserNotificationWorker with the supplied users' do
      allow(config).to receive(:channel_type).and_return('SLACK')
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::VaTestingUserNotificationWorker,
        hash_including(users: [user.id], platform: 'SLACK')
      )
      config.send(:send_notifications_to, [user.id])
    end

    it 'is a no-op for an empty user list' do
      expect(SidekiqWorker).not_to receive(:enqueue)
      config.send(:send_notifications_to, [])
    end

    it 'passes ai_agent_name from the configuration object' do
      allow(config).to receive(:channel_type).and_return('support_portal')
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::VaTestingUserNotificationWorker,
        hash_including(ai_agent_name: ai_agent.name)
      )

      config.send(:send_notifications_to, [user.id])
    end

    it 'omits ai_agent_name when ai_agent is nil' do
      allow(config).to receive(:channel_type).and_return('support_portal')
      config.instance_variable_set(:@ai_agent, nil)
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::VaTestingUserNotificationWorker,
        hash_excluding(:ai_agent_name)
      )

      config.send(:send_notifications_to, [user.id])
    end
  end

  describe '#add_users_to_channel' do
    it 'is a no-op on the base class (overridden by Slack/Msteams)' do
      expect { config.send(:add_users_to_channel) }.not_to raise_error
    end

    it 'returns nil so update_testing_group can chain into send_notifications_to safely' do
      expect(config.send(:add_users_to_channel)).to be_nil
    end
  end

  describe '#testing_channel_id' do
    it 'returns symbol id when present' do
      mapping.testing_group = { channels: [{ id: 'CH-SYM', channel_name: 'test-channel' }] }

      expect(config.send(:testing_channel_id)).to eq('CH-SYM')
    end

    it 'falls back to string id key when symbol id is absent' do
      mapping.testing_group = { channels: [{ 'id' => 'CH-123', 'channel_name' => 'test-channel' }] }

      expect(config.send(:testing_channel_id)).to eq('CH-123')
    end

    it 'returns nil when neither symbol nor string id exists' do
      mapping.testing_group = { channels: [{ channel_name: 'test-channel' }] }

      expect(config.send(:testing_channel_id)).to be_nil
    end
  end
end
