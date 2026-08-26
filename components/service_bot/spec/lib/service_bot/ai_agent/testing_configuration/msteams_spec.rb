# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe ServiceBot::AiAgent::TestingConfiguration::Msteams, type: :unit do
  let(:account) { Account.current }
  let(:ai_agent) { create_ai_agent }
  let(:user) { create_dummy_customer }
  let(:testing_config_service) { instance_double(ServiceBot::AiAgent::Services::TestingConfigService) }

  let(:mapping) do
    build_ai_agent_channel_mapping(
      ai_agent_id: ai_agent.id,
      channel: :MS_TEAMS,
      channel_instance_id: 'tenant-123'
    )
  end

  before do
    account.make_current
    User.current = user
    allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
    allow(testing_config_service).to receive(:set_activation_reminder)
    allow(testing_config_service).to receive(:clear_cache)
    allow(SidekiqWorker).to receive(:enqueue)
  end

  describe '#channel_type' do
    let(:params) { {} }
    let(:config) { described_class.new(mapping: mapping, ai_agent: ai_agent, params: params) }

    it 'returns MS_TEAMS' do
      expect(config.send(:channel_type)).to eq('MS_TEAMS')
    end
  end

  describe '#update_testing_group with channels' do
    let(:channels) { [{ id: 'CH1', channel_name: 'test-channel', team_name: 'QA' }] }
    let(:params) do
      {
        testing_mode: true,
        testing_group: { users: [user.id], channels: channels }
      }
    end
    let(:config) { described_class.new(mapping: mapping, ai_agent: ai_agent, params: params) }

    before do
      mapping.testing_mode = false
    end

    it 'stores channels in testing_group on mapping' do
      config.call
      tg = mapping.testing_group
      stored_channels = tg[:channels] || tg['channels']
      expect(stored_channels.map(&:symbolize_keys)).to eq(channels)
    end

    it 'stores users in testing_group on mapping' do
      config.call
      tg = mapping.testing_group
      stored_users = tg[:users] || tg['users']
      expect(stored_users).to eq([user.id])
    end
  end

  describe '#channels_from_params' do
    let(:channels) { [{ id: 'CH1', channel_name: 'test-channel' }] }
    let(:params) { { testing_mode: true, testing_group: { users: [user.id], channels: channels } } }
    let(:config) { described_class.new(mapping: mapping, ai_agent: ai_agent, params: params) }

    it 'returns channels from params' do
      expect(config.send(:channels_from_params).map(&:symbolize_keys)).to eq(channels)
    end
  end

  describe '#update_testing_group without channels' do
    let(:params) do
      {
        testing_mode: true,
        testing_group: { users: [user.id] }
      }
    end
    let(:config) { described_class.new(mapping: mapping, ai_agent: ai_agent, params: params) }

    before do
      mapping.testing_mode = false
    end

    it 'does not add channels to testing_group' do
      config.call
      tg = mapping.testing_group
      expect(tg[:channels]).to be_nil
      expect(tg['channels']).to be_nil
    end
  end

  describe '#channels_from_params' do
    let(:channels) { [{ id: 'CH1', channel_name: 'test-channel', team_name: 'QA' }] }
    let(:params) { { testing_group: { channels: channels } } }
    let(:config) { described_class.new(mapping: mapping, ai_agent: ai_agent, params: params) }

    it 'returns channels from params' do
      expect(config.send(:channels_from_params).map(&:symbolize_keys)).to eq(channels)
    end
  end

  describe '#add_users_to_channel' do
    let(:channels) { [{ id: 'CH1', channel_name: 'test-channel', team_name: 'QA' }] }
    let(:user_manager) { instance_double(ServiceBot::Msteams::TestingUserManager, call: nil) }
    let(:params) do
      {
        testing_mode: true,
        testing_group: { users: [user.id], channels: channels }
      }
    end
    let(:config) { described_class.new(mapping: mapping, ai_agent: ai_agent, params: params) }

    before do
      mapping.testing_mode = false
      allow(ServiceBot::Msteams::TestingUserManager).to receive(:new).and_return(user_manager)
    end

    it 'invites the activation users to the testing channel via TestingUserManager' do
      expect(ServiceBot::Msteams::TestingUserManager).to receive(:new).with(
        'CH1', [user.id]
      ).and_return(user_manager)
      expect(user_manager).to receive(:call)
      config.call
    end

    context 'when no testing channel is configured' do
      let(:channels) { [] }

      it 'does not invoke TestingUserManager' do
        expect(ServiceBot::Msteams::TestingUserManager).not_to receive(:new)
        config.call
      end
    end

    context 'on a subsequent activation that adds new users' do
      let(:existing_user) { create_dummy_customer }
      let(:params) do
        {
          testing_mode: true,
          testing_group: { users: [existing_user.id, user.id], channels: channels }
        }
      end

      before do
        mapping.testing_mode = true
        mapping.testing_group = { users: [existing_user.id], channels: channels }
      end

      it 'invites all requested users from params' do
        expect(ServiceBot::Msteams::TestingUserManager).to receive(:new).with(
          'CH1', match_array([existing_user.id, user.id])
        ).and_return(user_manager)
        config.call
      end
    end

    context 'when TestingUserManager raises' do
      it 'logs and swallows the error so deploy is not blocked' do
        allow(ServiceBot::Msteams::TestingUserManager).to receive(:new).and_raise(StandardError, 'boom')
        expect(Rails.logger).to receive(:error).with(/Msteams#add_users_to_channel failed: boom/)
        expect { config.call }.not_to raise_error
      end
    end
  end
end
