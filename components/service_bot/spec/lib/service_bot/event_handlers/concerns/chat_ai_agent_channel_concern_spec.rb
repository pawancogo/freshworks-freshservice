# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern, type: :unit do
  let(:consumer_class) do
    Class.new do
      include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

      def initialize(params = nil)
        @params = params
      end
    end
  end

  describe '#channel_type_param' do
    it 'returns nil when @params was never set' do
      obj = consumer_class.allocate
      expect(obj.send(:channel_type_param)).to be_nil
    end

    it 'returns nil when @params is nil' do
      expect(consumer_class.new(nil).send(:channel_type_param)).to be_nil
    end

    it 'returns nil when @params has no channel keys' do
      expect(consumer_class.new({}.with_indifferent_access).send(:channel_type_param)).to be_nil
    end

    it 'returns snake_case channel_type when present' do
      params = { channel_type: 'SLACK' }.with_indifferent_access
      expect(consumer_class.new(params).send(:channel_type_param)).to eq('SLACK')
    end

    it 'returns camelCase channelType when channel_type is blank' do
      params = { channelType: 'MS_TEAMS' }.with_indifferent_access
      expect(consumer_class.new(params).send(:channel_type_param)).to eq('MS_TEAMS')
    end

    it 'prefers channel_type over channelType when both are set' do
      params = { channel_type: 'SLACK', channelType: 'MS_TEAMS' }.with_indifferent_access
      expect(consumer_class.new(params).send(:channel_type_param)).to eq('SLACK')
    end

    it 'falls back to action_block channel_type for Slack interaction payloads' do
      params = { action_block: { channel_type: 'SLACK' } }.with_indifferent_access
      expect(consumer_class.new(params).send(:channel_type_param)).to eq('SLACK')
    end

    it 'falls back to metadata channel_context channel_type' do
      params = { metadata: { channel_context: { channel_type: 'support_portal' } } }.with_indifferent_access
      expect(consumer_class.new(params).send(:channel_type_param)).to eq('support_portal')
    end
  end

  describe '#active_agent_channel_mapping_exists_for_account_level?' do
    let(:account) { instance_double(Account, id: 42) }
    let(:params) { { channel_type: 'SLACK' }.with_indifferent_access }
    let(:handler) { consumer_class.new(params) }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    it 'delegates to AiAgentChannelMapping with account id and channel_type param' do
      expect(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
        .with(42, 'SLACK')
        .and_return(true)

      expect(handler.send(:active_agent_channel_mapping_exists_for_account_level?)).to be(true)
    end

    it 'returns false when no active mapping exists' do
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
        .with(42, 'SLACK')
        .and_return(false)

      expect(handler.send(:active_agent_channel_mapping_exists_for_account_level?)).to be(false)
    end
  end

  describe '#chat_ai_agent_deployed_in_account_level?' do
    let(:account) { instance_double(Account, id: 42) }
    let(:params) { { channel_type: 'support_portal' }.with_indifferent_access }
    let(:handler) { consumer_class.new(params) }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    it 'is true when studio is enabled and an active channel mapping exists' do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
        .with(42, 'support_portal')
        .and_return(true)

      expect(handler.send(:chat_ai_agent_deployed_in_account_level?)).to be(true)
    end

    it 'is false when studio is disabled even if a mapping exists' do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
        .with(42, 'support_portal')
        .and_return(true)

      expect(handler.send(:chat_ai_agent_deployed_in_account_level?)).to be(false)
    end

    it 'is false when studio is enabled but no active mapping exists' do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
        .with(42, 'support_portal')
        .and_return(false)

      expect(handler.send(:chat_ai_agent_deployed_in_account_level?)).to be(false)
    end

    it 'memoizes the result on repeated calls' do
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      expect(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
        .once
        .and_return(true)

      2.times { handler.send(:chat_ai_agent_deployed_in_account_level?) }
    end
  end
end
