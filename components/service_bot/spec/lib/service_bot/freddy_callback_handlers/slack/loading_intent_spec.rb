# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent do

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def params(scope: 'DM')
    {
      "product": "freshservice",
      "advice_callback_url": "https://share-srh.freshttl.com/answer_bot/freddyintent",
      "account_id": Account.current.id,
      "query_text": "vpn",
      "query_text_locale": "en",
      "channel_product": "SLACK",
      "channel_context": {
        "user_email": User.current.email,
        "fs_request_id": "775d6650-70f3-4a1c-a572-06b1f7746aff",
        "user_id": User.current.id,
        "channel_type": "SLACK",
        "channel_id": "12345",
        "scope": scope,
        "intent_preferences": {
          "solution_articles_enabled": true,
          "service_items_enabled": true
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
      expect(ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent.new(params: params).call).to be nil
    end

  end

  context 'when solution articles result are not posted to channel' do
    it 'enqueues to sidekiq worker' do
      Sidekiq::Testing.inline! do
        allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:message_already_sent?).and_return(false)
        expect_any_instance_of(ServiceBot::Slack::LoadingIntentHandler).to receive(:call).at_least(:once)
        ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent.new(params: params).call
      end
    end
  end

  context 'when scope is GROUP' do
    it 'does not enqueue to sidekiq worker' do
      expect(ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent.new(params: params(scope: 'GROUP')).call).to be nil
    end

    context 'when slack_group_streaming is enabled' do
      it 'enqueues to sidekiq worker even in GROUP scope' do
        Sidekiq::Testing.inline! do
          allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
          allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:message_already_sent?).and_return(false)
          expect_any_instance_of(ServiceBot::Slack::LoadingIntentHandler).to receive(:call).at_least(:once)
          ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent.new(params: params(scope: 'GROUP')).call
        end
      end
    end
  end

  describe '#add_eyes_emoji_to_thread' do
    let(:emoji_params) do
      params(scope: 'GROUP').deep_merge(
        channel_context: {
          is_parent_message: true,
          channel_thread_id: '1234567.000100',
          ext_channel_id: 'C123456',
          channel_unique_id: 'WORKSPACE123',
          group_whitelist_state: 1
        }
      )
    end

    context 'when should_add_eyes_emoji? is true' do
      it 'adds eyes emoji to thread' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:message_already_sent?).and_return(false)

        handler = ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent.new(params: emoji_params)
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(Account.current).to receive(:mee_slack_reactions_write?).and_return(true)
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)

        current_workspace = double('CurrentWorkspace')
        allow(current_workspace).to receive(:slack_app_gte?).and_return(true)
        allow(handler).to receive(:current_workspace).and_return(current_workspace)

        post_emoji = double('PostEmoji')
        expect(ServiceBot::Actions::PostEmoji).to receive(:new).with(
          payload: hash_including(
            thread_id: '1234567.000100',
            body: hash_including(
              realm_emoji_identifier: 'eyes',
              realm: 'slack'
            )
          )
        ).and_return(post_emoji)
        expect(post_emoji).to receive(:call)

        handler.call
      end
    end

    context 'when PostEmoji fails' do
      it 'logs the error and does not raise exception' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:message_already_sent?).and_return(false)

        handler = ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent.new(params: emoji_params)
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(Account.current).to receive(:mee_slack_reactions_write?).and_return(true)
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)

        current_workspace = double('CurrentWorkspace')
        allow(current_workspace).to receive(:slack_app_gte?).and_return(true)
        allow(handler).to receive(:current_workspace).and_return(current_workspace)

        allow(ServiceBot::Actions::PostEmoji).to receive(:new).and_raise(StandardError, 'API error')
        allow(Rails.logger).to receive(:error)

        expect(Rails.logger).to receive(:error).with(/Failed to add eyes emoji/)
        expect { handler.call }.not_to raise_error
      end
    end
  end

  describe '#can_post_emoji?' do
    let(:emoji_params) do
      params(scope: 'GROUP').deep_merge(
        channel_context: {
          is_parent_message: true,
          channel_thread_id: '1234567.000100',
          channel_unique_id: 'WORKSPACE123'
        }
      )
    end

    it 'returns false when mee_slack_reactions_write? is false' do
      handler = ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent.new(params: emoji_params)
      allow(Account.current).to receive(:mee_slack_reactions_write?).and_return(false)
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)

      expect(handler.send(:can_post_emoji?)).to be false
    end

    it 'returns false when va_summarize_enabled? is false' do
      handler = ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent.new(params: emoji_params)
      allow(Account.current).to receive(:mee_slack_reactions_write?).and_return(true)
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(false)

      expect(handler.send(:can_post_emoji?)).to be false
    end

    it 'returns false when slack_app_gte? is false' do
      handler = ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent.new(params: emoji_params)
      allow(Account.current).to receive(:mee_slack_reactions_write?).and_return(true)
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)

      current_workspace = double('CurrentWorkspace')
      allow(current_workspace).to receive(:slack_app_gte?).and_return(false)
      allow(handler).to receive(:current_workspace).and_return(current_workspace)

      expect(handler.send(:can_post_emoji?)).to be false
    end
  end
end
