# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Validators::VaTestingAccessValidator, type: :unit do
  let(:account) { Account.current }

  let(:base_params) do
    {
      event: 'MESSAGE_RECEIVED',
      channel_type: 'SLACK',
      client: { channel_unique_id: 'T012WORKSPACE' },
      group_id: nil,
      metadata: { source: 'DM' }
    }.with_indifferent_access
  end

  before do
    account.make_current
  end

  def stub_agent_deployed(deployed:, channel_type: 'SLACK')
    allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
      .with(account.id, channel_type)
      .and_return(deployed)
  end

  describe 'testing_config_service selection' do
    context 'when agent is deployed on SLACK at account level' do
      before { stub_agent_deployed(deployed: true, channel_type: 'SLACK') }

      it 'memoizes ServiceBot::AiAgent::Services::TestingConfigService (line 63)' do
        ai_svc = instance_double(ServiceBot::AiAgent::Services::TestingConfigService, testing_mode_enabled?: false)

        expect(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).once.with(
          channel_type: 'SLACK',
          channel_instance_id: 'T012WORKSPACE'
        ).and_return(ai_svc)

        validator = described_class.new(base_params)
        validator.send(:testing_config_service)
        validator.send(:testing_config_service)
      end
    end

    context 'when agent is deployed on MS_TEAMS at account level' do
      let(:msteams_params) { base_params.merge(channel_type: 'MS_TEAMS').with_indifferent_access }

      before { stub_agent_deployed(deployed: true, channel_type: 'MS_TEAMS') }

      it 'uses AiAgent::Services::TestingConfigService for MS_TEAMS (line 63)' do
        ai_svc = instance_double(ServiceBot::AiAgent::Services::TestingConfigService, testing_mode_enabled?: false)

        expect(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).once.with(
          channel_type: 'MS_TEAMS',
          channel_instance_id: 'T012WORKSPACE'
        ).and_return(ai_svc)

        described_class.new(msteams_params).send(:testing_config_service)
      end
    end

    context 'when studio is enabled but agent is not deployed on the channel' do
      before do
        allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
          .with(account.id, 'SLACK')
          .and_return(false)
      end

      it 'memoizes legacy ServiceBot::Services::TestingConfigService' do
        legacy_svc = instance_double(ServiceBot::Services::TestingConfigService, testing_mode_enabled?: false)

        expect(ServiceBot::Services::TestingConfigService).to receive(:new).once.with(
          params: { channel_type: 'SLACK', workspace_id: 'T012WORKSPACE' }
        ).and_return(legacy_svc)

        validator = described_class.new(base_params)
        validator.send(:testing_config_service)
      end
    end

    context 'when agent is deployed but channel is GCHAT' do
      let(:gchat_params) { base_params.merge(channel_type: 'GCHAT').with_indifferent_access }

      before { stub_agent_deployed(deployed: true, channel_type: 'GCHAT') }

      it 'uses legacy ServiceBot::Services::TestingConfigService (GCHAT not in line 63 branch)' do
        legacy_svc = instance_double(ServiceBot::Services::TestingConfigService, testing_mode_enabled?: false)

        expect(ServiceBot::Services::TestingConfigService).to receive(:new).once.with(
          params: { channel_type: 'GCHAT', workspace_id: 'T012WORKSPACE' }
        ).and_return(legacy_svc)

        described_class.new(gchat_params).send(:testing_config_service)
      end
    end

    context 'when Account#chat_ai_agent_studio_enabled? is false' do
      before { stub_agent_deployed(deployed: false, channel_type: 'SLACK') }

      it 'memoizes ServiceBot::Services::TestingConfigService' do
        legacy_svc = instance_double(ServiceBot::Services::TestingConfigService, testing_mode_enabled?: false)

        expect(ServiceBot::Services::TestingConfigService).to receive(:new).once.with(
          params: { channel_type: 'SLACK', workspace_id: 'T012WORKSPACE' }
        ).and_return(legacy_svc)

        validator = described_class.new(base_params)
        validator.send(:testing_config_service)
        validator.send(:testing_config_service)
      end
    end
  end

  describe 'PLATFORMS' do
    it 'includes SLACK, MS_TEAMS, and GCHAT' do
      expect(described_class::PLATFORMS).to eq(%w[SLACK MS_TEAMS GCHAT])
    end

    it 'is frozen' do
      expect(described_class::PLATFORMS).to be_frozen
    end
  end

  describe '#restricted_platforms?' do
    def build_validator(overrides = {})
      params = {
        event: 'MESSAGE_RECEIVED',
        channel_type: 'SLACK',
        client: { channel_unique_id: 'ws_123' },
        metadata: { source: 'DM' }
      }.merge(overrides).with_indifferent_access
      described_class.new(params)
    end

    context 'when Freshchannel sends camelCase keys (channelType, channelUniqueId) for DM' do
      let(:camel_params) do
        {
          event: 'MESSAGE_RECEIVED',
          channelType: 'MS_TEAMS',
          client: { channelUniqueId: 'abe92291-f109-4e88-9d54-2259bb87bd6c' },
          metadata: { source: 'DM' }
        }.with_indifferent_access
      end

      it 'treats channelType as channel_type for platform checks' do
        validator = described_class.new(camel_params)
        expect(validator.send(:restricted_platforms?)).to be true
      end

      it 'reads workspace id from client.channelUniqueId' do
        validator = described_class.new(camel_params)
        expect(validator.instance_variable_get(:@workspace_id)).to eq('abe92291-f109-4e88-9d54-2259bb87bd6c')
      end
    end

    it 'returns true for GCHAT' do
      validator = build_validator(channel_type: 'GCHAT')
      expect(validator.send(:restricted_platforms?)).to be true
    end

    it 'returns true for SLACK' do
      validator = build_validator(channel_type: 'SLACK')
      expect(validator.send(:restricted_platforms?)).to be true
    end

    it 'returns true for MS_TEAMS' do
      validator = build_validator(channel_type: 'MS_TEAMS')
      expect(validator.send(:restricted_platforms?)).to be true
    end

    it 'returns false for an unknown platform' do
      validator = build_validator(channel_type: 'ZOOM')
      expect(validator.send(:restricted_platforms?)).to be false
    end

    it 'is not restricted when channel_type is absent (nil&.in? is nil on line 30)' do
      params = {
        event: 'MESSAGE_RECEIVED',
        client: { channel_unique_id: 'ws_123' },
        metadata: { source: 'DM' }
      }.with_indifferent_access
      validator = described_class.new(params)
      expect(validator.send(:restricted_platforms?)).to be_nil
    end

    it 'returns true when channel_type is in PLATFORMS via channelType (line 30)' do
      validator = described_class.new(
        {
          event: 'MESSAGE_RECEIVED',
          channelType: 'MS_TEAMS',
          client: { channel_unique_id: 'ws-99' },
          metadata: { source: 'DM' }
        }.with_indifferent_access
      )
      expect(validator.send(:restricted_platforms?)).to be true
    end

    it 'uses channel_type&.in?(PLATFORMS) so MS_TEAMS matches line 30' do
      validator = described_class.new(
        base_params.merge(channel_type: 'MS_TEAMS', channelType: nil).with_indifferent_access
      )
      expect(validator.send(:channel_type)).to eq('MS_TEAMS')
      expect(validator.send(:restricted_platforms?)).to be true
    end
  end

  describe '#valid?' do
    let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    before do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
      allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
    end

    def build_validator(overrides = {})
      params = {
        event: 'MESSAGE_RECEIVED',
        channel_type: 'SLACK',
        client: { channel_unique_id: 'ws_123' },
        metadata: { source: 'DM' }
      }.merge(overrides).with_indifferent_access
      described_class.new(params)
    end

    context 'when platform is GCHAT but testing mode is disabled' do
      it 'returns true (skips validation)' do
        allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
        validator = build_validator(channel_type: 'GCHAT')
        expect(validator.valid?).to be true
      end
    end

    context 'when platform is GCHAT, testing mode enabled, and user is in testing group' do
      before do
        @agent.make_current
        allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
      end

      it 'returns true' do
        allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(true)
        allow(testing_config_service).to receive(:user_in_testing_group?).and_return(true)
        validator = build_validator(channel_type: 'GCHAT', metadata: { source: 'DM' })
        expect(validator.valid?).to be true
      end
    end

    context 'when platform is GCHAT, testing mode enabled, and user is NOT in testing group' do
      before do
        @agent.make_current
        allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
      end

      it 'returns false' do
        allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(true)
        allow(testing_config_service).to receive(:user_in_testing_group?).and_return(false)
        validator = build_validator(channel_type: 'GCHAT', metadata: { source: 'DM' })
        expect(validator.valid?).to be false
      end
    end

    context 'when platform is not restricted' do
      it 'returns true (skips validation)' do
        validator = build_validator(channel_type: 'ZOOM')
        expect(validator.valid?).to be true
      end
    end
  end
end
