# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::LoadingIntent do

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def params(scope: 'DM')
    {
      "product": "freshservice",
      "advice_callback_url": "https://acmecorp.freshttl.com/answer_bot/freddy/intent",
      "account_id": Account.current.id,
      "query_text": "laptop",
      "query_text_locale": "en",
      "channel_type": "chat",
      "channel_product": "ms_teams",
      "channel_context": {
        "scope": scope,
        "fs_request_id": "775d6650-70f3-4a1c-a572-06b1f7746aff",
        "user_id": User.current.id,
        "channel_params": {
          "metadata": {
            "requestTag": "0f859f83-ccaf-41db-aedb-2a19e7aa04a6"
          },
          "channelType": "MS_TEAMS",
        }
      },
      "responses": [
        {
          "intent_type": "loading"
        }
      ]
    }.with_indifferent_access
  end

  context 'when solution articles result are already posted to channel' do
    it 'does not enqueue to sidekiq worker' do
      allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:message_already_sent?).and_return(true)
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::LoadingIntent.new(params: params).call).to be nil
    end

  end

  context 'when solution articles result are not posted to channel' do
    it 'enqueues to sidekiq worker' do
      Sidekiq::Testing.inline! do
        allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:message_already_sent?).and_return(false)
        expect_any_instance_of(ServiceBot::Msteams::LoadingIntentHandler).to receive(:call).at_least(:once)
        ServiceBot::FreddyCallbackHandlers::Msteams::LoadingIntent.new(params: params).call
      end
    end
  end

  context 'when scope is GROUP' do
    it 'does not enqueue to sidekiq worker' do
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::LoadingIntent.new(params: params(scope: 'GROUP')).call).to be nil
    end
  end
end
