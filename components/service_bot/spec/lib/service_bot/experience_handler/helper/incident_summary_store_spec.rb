# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Helper::IncidentSummaryStore, type: :unit do
  let(:account) { instance_double(Account, id: 10, chat_ai_agent_studio_enabled?: studio_enabled) }
  let(:user) { instance_double(User, id: 20) }
  let(:studio_enabled) { false }

  let(:store) do
    Class.new do
      include ServiceBot::ExperienceHandler::Helper::IncidentSummaryStore

      attr_reader :account, :user, :params

      def initialize(account:, user:)
        @account = account
        @user = user
        @params = {}.with_indifferent_access
        @channel_type = 'support_portal'
      end

      def conversation_id
        'conv-test'
      end
    end.new(account: account, user: user)
  end

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#incident_summary_wait_config (via send)' do
    context 'when Account#chat_ai_agent_studio_enabled? is false' do
      let(:studio_enabled) { false }

      it 'uses default MAX_RETRIES and SLEEP_DURATION' do
        expect(store.send(:incident_summary_wait_config)).to eq(
          [ServiceBot::ExperienceHandler::Helper::IncidentSummaryStore::MAX_RETRIES,
           ServiceBot::ExperienceHandler::Helper::IncidentSummaryStore::SLEEP_DURATION]
        )
      end
    end

    context 'when Account#chat_ai_agent_studio_enabled? is true' do
      let(:studio_enabled) { true }

      it 'uses AGENT_STUDIO_MAX_RETRIES and AGENT_STUDIO_SLEEP_DURATION' do
        expect(store.send(:incident_summary_wait_config)).to eq(
          [ServiceBot::ExperienceHandler::Helper::IncidentSummaryStore::AGENT_STUDIO_MAX_RETRIES,
           ServiceBot::ExperienceHandler::Helper::IncidentSummaryStore::AGENT_STUDIO_SLEEP_DURATION]
        )
      end
    end
  end
end
