# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::MessageHelper, type: :unit do
  let(:host_class) do
    Class.new do
      include ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::MessageHelper

      def initialize(params = {})
        @params = params
      end
    end
  end

  it 'returns true for conversational_support_enabled? when conversational support and summarize are enabled' do
    allow(Account.current).to receive(:conversational_support_in_slack_channel?).and_return(true)
    allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)

    expect(host_class.new.send(:conversational_support_enabled?)).to be true
  end

  it 'returns true for conversational_support_enabled? when agent studio is enabled' do
    allow(Account.current).to receive(:conversational_support_in_slack_channel?).and_return(false)
    allow(Account.current).to receive(:va_summarize_enabled?).and_return(false)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
    allow_any_instance_of(host_class).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)

    expect(host_class.new.send(:conversational_support_enabled?)).to be true
  end

  it 'returns false for conversational_support_enabled? when both paths are disabled' do
    allow(Account.current).to receive(:conversational_support_in_slack_channel?).and_return(false)
    allow(Account.current).to receive(:va_summarize_enabled?).and_return(false)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)

    expect(host_class.new.send(:conversational_support_enabled?)).to be false
  end

  describe '#channel_type_param (Teams override)' do
    it 'defaults to MS_TEAMS when params omit channel keys' do
      inst = host_class.new({}.with_indifferent_access)
      expect(inst.send(:channel_type_param)).to eq('MS_TEAMS')
    end

    it 'uses snake_case channel_type from params when present' do
      inst = host_class.new({ channel_type: 'MS_TEAMS' }.with_indifferent_access)
      expect(inst.send(:channel_type_param)).to eq('MS_TEAMS')
    end

    it 'uses camelCase channelType when channel_type is blank' do
      inst = host_class.new({ channelType: 'MS_TEAMS' }.with_indifferent_access)
      expect(inst.send(:channel_type_param)).to eq('MS_TEAMS')
    end
  end
end
