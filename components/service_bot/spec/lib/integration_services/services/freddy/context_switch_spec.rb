# frozen_string_literal: true

require 'rspec'

RSpec.describe IntegrationServices::Services::Freddy::ContextSwitch do

  context 'when channel_message_id is null in channel context' do
    it 'sets the external_thread_id from channel thread id' do
      context_switch = IntegrationServices::Services::Freddy::ContextSwitch.new(params: payload(scope: 'GROUP').slice(:conversation_id, :channel_context).deep_merge({ channel_context: { channel_message_id: nil } }))
      expect(context_switch.send(:payload)[:external_thread_id]).to eq("1619234382.000400")
    end
  end

  context 'when channel_message_id is present in channel context' do
    it 'sets the external_thread_id from channel message id' do
      context_switch = IntegrationServices::Services::Freddy::ContextSwitch.new(params: payload(scope: 'GROUP').slice(:conversation_id, :channel_context).deep_merge({ channel_context: { channel_message_id: "1619234658.000500" } }))
      expect(context_switch.send(:payload)[:external_thread_id]).to eq("1619234658.000500")
    end
  end

  context 'when channel context is present in params' do
    it 'sets payload with conversation_id, channel_product, user_id, external_id, external_thread_id' do
      context_switch = IntegrationServices::Services::Freddy::ContextSwitch.new(params: payload(scope: 'GROUP').slice(:conversation_id, :channel_context))
      expect(context_switch.send(:payload)).to eq({ conversation_id: "391ac4a0-12ba-4e82-b455-c33948484bfd", channel_product: "SLACK", user_id: 1, external_id: 1234, external_thread_id: "1619234658.000500", group_id: 1234, thread_id: nil })
    end
  end

  it 'calls FreshpipeServices::PushToCentral with central_payload' do
    context_switch = IntegrationServices::Services::Freddy::ContextSwitch.new(params: payload(scope: 'GROUP').slice(:conversation_id, :channel_context))
    expect(FreshpipeServices::PushToCentral).to receive(:new).with(:central_v2).and_return(double(perform: true))
    context_switch.call
  end

  def payload(scope: 'DM')
    { "product": "freshservice", "advice_callback_url": "https://06fb3bae0ba6.ngrok.io/answer_bot/freddy/slack/intent", "account_id": "1", "group_id": "1000001468", "query_text": "printer issues", "query_text_locale": "en", "intent_preferences": { "smalltalk_enabled": true, "solution_articles_enabled": true, "solution_articles_include_private": true, "solution_articles_size": 10, "service_items_enabled": true, "service_items_include_private": true, "service_items_size": 10, "static_actions_enabled": true, "static_action_classes": %w[fservice_agent_actions fservice_requester_actions], "canned_responses_enabled": false, "canned_responses_size": 3, "include_solution_article_description": true, "include_service_item_description": true }, "conversation_id": "391ac4a0-12ba-4e82-b455-c33948484bfd", "message_id": "1619234658.000500", "channel_type": "chat", "channel_product": "slack", "channel_context": { "user_email": "sample@freshservice.com", "channel_id": 1569, "channel_type": "SLACK", "account_id": 26385, "request_id": "53dead53-292d-42f3-92e6-26a0a8aa0911", "portal_id": 1000001468, "recieved_at": 1619214860329, "fs_request_id": "34dee75b-a7fa-4751-bc94-4e570e0e86f7", "user_id": 1, "event_type": "app_mention", "channel_message_id": "1619234658.000500", "channel_thread_id": "1619234382.000400", "group_id": 1234, scope: scope }, "responses": [{ "message_id": "068622f9-d58f-406e-affe-5cf250bc85c4", "trace_id": "88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", "intent_type": "solution_articles", "intent_meta": { "articles": [{ "id_at_source": "1", "source_product": "freshservice", "locale": "en", "title_text": "Printer issues", "description_text": " Printer issues ", "description_html": "<p>Printer issues</p>" }, { "id_at_source": "3", "source_product": "freshservice", "locale": "en", "title_text": "Printer issues", "description_text": " Printer issues ", "description_html": "<p>Printer issues</p>" }, { "id_at_source": "2", "source_product": "freshservice", "locale": "en", "title_text": "Printer issues", "description_text": " Printer issues ", "description_html": "<p>Printer issues</p>" }] } }], "id": "slack" }.with_indifferent_access
  end
end
