# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent do

  context 'when va_summarize is enabled' do
    context 'when conversational_support_in_slack_channel flag is enabled' do
      context 'when scope is GROUP' do
        it 'sends the context switch event to freddy' do
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
          allow(Sidekiq::Worker).to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, params: payload.slice(:conversation_id, :channel_context)).and_return(double('Sidekiq::Worker'))
          ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: payload(scope: 'GROUP')).call
        end
      end
    end

    context 'when conversational_support_in_slack_channel flag is disabled' do
      context 'when scope is DM' do
        it 'skips sending the context switch event' do
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
          expect(Sidekiq::Worker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, params: payload(scope: 'GROUP'))
          ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: payload).call
        end
      end

      context 'when scope is GROUP' do
        it 'skips sending the context switch event' do
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
          expect(Sidekiq::Worker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, params: payload(scope: 'GROUP'))
          ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: payload(scope: 'GROUP')).call
        end
      end
    end
  end

  context 'when channel_type is GCHAT and va_summarize is enabled' do
    it 'sends the context switch event via gchat_enabled?' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      gchat_payload = payload(scope: 'GROUP')
      gchat_payload[:channel_context][:channel_type] = 'GCHAT'
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::FreddyContextSwitchWorker,
        params: gchat_payload.slice(:conversation_id, :channel_context)
      )
      described_class.new(params: gchat_payload).call
    end
  end

  context 'when va_summarize is disabled and conversational_support_in_slack_channel flag is enabled' do
    context 'when scope is GROUP' do
      it 'skips sending the context switch event to freddy' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        expect(Sidekiq::Worker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, params: payload(scope: 'GROUP'))
        ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent.new(params: payload(scope: 'GROUP')).call
      end
    end
  end

  def payload(scope: 'DM')
    { "product": "freshservice", "advice_callback_url": "https://06fb3bae0ba6.ngrok.io/answer_bot/freddy/slack/intent", "account_id": "1", "group_id": "1000001468", "query_text": "printer issues", "query_text_locale": "en", "intent_preferences": { "smalltalk_enabled": true, "solution_articles_enabled": true, "solution_articles_include_private": true, "solution_articles_size": 10, "service_items_enabled": true, "service_items_include_private": true, "service_items_size": 10, "static_actions_enabled": true, "static_action_classes": %w[fservice_agent_actions fservice_requester_actions], "canned_responses_enabled": false, "canned_responses_size": 3, "include_solution_article_description": true, "include_service_item_description": true }, "conversation_id": "391ac4a0-12ba-4e82-b455-c33948484bfd", "message_id": "1619234658.000500", "channel_type": "chat", "channel_product": "slack", "channel_context": { "user_email": "sample@freshservice.com", "channel_id": 1569, "channel_type": "SLACK", "account_id": 26385, "request_id": "53dead53-292d-42f3-92e6-26a0a8aa0911", "portal_id": 1000001468, "recieved_at": 1619214860329, "fs_request_id": "34dee75b-a7fa-4751-bc94-4e570e0e86f7", "user_id": 1, "event_type": "app_mention", "channel_message_id": "1619234658.000500", "channel_thread_id": "1619234382.000400", "group_id": 1234, scope: scope }, "responses": [{ "message_id": "068622f9-d58f-406e-affe-5cf250bc85c4", "trace_id": "88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", "intent_type": "solution_articles", "intent_meta": { "articles": [{ "id_at_source": "1", "source_product": "freshservice", "locale": "en", "title_text": "Printer issues", "description_text": " Printer issues ", "description_html": "<p>Printer issues</p>" }, { "id_at_source": "3", "source_product": "freshservice", "locale": "en", "title_text": "Printer issues", "description_text": " Printer issues ", "description_html": "<p>Printer issues</p>" }, { "id_at_source": "2", "source_product": "freshservice", "locale": "en", "title_text": "Printer issues", "description_text": " Printer issues ", "description_html": "<p>Printer issues</p>" }] } }], "id": "slack" }.with_indifferent_access
  end
end
