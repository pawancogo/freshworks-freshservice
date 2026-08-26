# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::AppMention do

  def solution_params
    {"product":"freshservice", "advice_callback_url":"https://06fb3bae0ba6.ngrok.io/answer_bot/freddy/slack/intent", "account_id":"1", "group_id":"1000001468", "query_text":"printer issues", "query_text_locale":"en", "intent_preferences":{"smalltalk_enabled":true, "solution_articles_enabled":true, "solution_articles_include_private":true, "solution_articles_size":10, "service_items_enabled":true, "service_items_include_private":true, "service_items_size":10, "static_actions_enabled":true, "static_action_classes":%w[fservice_agent_actions fservice_requester_actions], "canned_responses_enabled":false, "canned_responses_size":3, "include_solution_article_description":true, "include_service_item_description":true}, "conversation_id":"391ac4a0-12ba-4e82-b455-c33948484bfd", "message_id":"1619234658.000500", "channel_type":"chat", "channel_product":"slack", "channel_context":{"user_email":"sample@freshservice.com", "channel_id":1569, "channel_type":"SLACK", "account_id":26385, "request_id":"53dead53-292d-42f3-92e6-26a0a8aa0911", "portal_id":1000001468, "recieved_at":1619214860329, "fs_request_id":"34dee75b-a7fa-4751-bc94-4e570e0e86f7", "user_id":1, "event_type":"app_mention", "channel_message_id":"1619234658.000500", "channel_thread_id":"1619234382.000400", "group_id":1234}, "responses":[{"message_id":"068622f9-d58f-406e-affe-5cf250bc85c4", "trace_id":"88fbb5b6-efdc-49ae-8b05-de19d8f3c49b", "intent_type":"solution_articles", "intent_meta":{"articles":[{"id_at_source":"1", "source_product":"freshservice", "locale":"en", "title_text":"Printer issues", "description_text":" Printer issues ", "description_html":"<p>Printer issues</p>"}, {"id_at_source":"3", "source_product":"freshservice", "locale":"en", "title_text":"Printer issues", "description_text":" Printer issues ", "description_html":"<p>Printer issues</p>"}, {"id_at_source":"2", "source_product":"freshservice", "locale":"en", "title_text":"Printer issues", "description_text":" Printer issues ", "description_html":"<p>Printer issues</p>"}]}}], "id":"slack"}.with_indifferent_access
  end

  def service_item_params
    {"product":"freshservice", "advice_callback_url":"https://cb39632864f0.ngrok.io/answer_bot/freddy/slack/intent", "account_id":"1", "group_id":"1000001468", "query_text":"need adobe", "query_text_locale":"en", "intent_preferences":{"smalltalk_enabled":true, "solution_articles_enabled":true, "solution_articles_include_private":true, "solution_articles_size":10, "service_items_enabled":true, "service_items_include_private":true, "service_items_size":10, "static_actions_enabled":true, "static_action_classes":%w[fservice_agent_actions fservice_requester_actions], "canned_responses_enabled":false, "canned_responses_size":3, "include_solution_article_description":true, "include_service_item_description":true}, "conversation_id":"e2ece2bd-0ad1-4fd1-a960-1c85de698b0d", "message_id":"1619234658.000500", "channel_type":"chat", "channel_product":"slack", "channel_context":{"user_email":"sample@freshservice.com", "channel_id":1234, "channel_type":"SLACK", "account_id":26385, "request_id":"53dead53-292d-42f3-92e6-26a0a8aa0911", "portal_id":1000001468, "recieved_at":1619214860329, "fs_request_id":"950e3f1d-99a0-4d58-b103-11d021b02000", "user_id":1, "event_type":"app_mention", "channel_message_id":"1619234658.000500", "channel_thread_id":"1619234382.000400", "group_id":1101}, "responses":[{"message_id":"9a4ba763-1b9a-4ceb-9fc2-e4f9b015f76b", "trace_id":"c9e74805-22c9-461a-bc63-df590fac4fb4", "intent_type":"service_items", "intent_meta":{"service_items":[{"id_at_source":"1", "source_product":"freshservice", "locale":"en", "title_text":"Adobe Illustrator CC", "short_description_text":"Request for Adobe Illustrator CC", "description_text":"description", "links":["https://suryabot-test.freshgame.com/support/catalog/items/33"]}]}}], "id":"slack"}.with_indifferent_access
  end

  def unknown_intent_params
    {"product":"freshservice", "advice_callback_url":"https://surya-servicebot-staging-aug-2.freshmrr.com/answer_bot/freddy/slack/intent", "account_id":"1", "group_id":"797", "query_text":"asljdflasjdfljsaldfjaslkdfjsalfjsdkjk", "query_text_locale":"en", "intent_preferences":{"smalltalk_enabled":false, "solution_articles_enabled":true, "solution_articles_include_private":true, "solution_articles_size":10, "service_items_enabled":true, "service_items_include_private":true, "service_items_size":10, "static_actions_enabled":false, "static_action_classes":%w[fservice_agent_actions fservice_requester_actions], "canned_responses_enabled":false, "canned_responses_size":3, "include_solution_article_description":true, "include_service_item_description":true}, "conversation_id":"dda3ff03-71d7-422e-9972-133e197302cf", "message_id":"1629201990.000500", "channel_type":"chat", "channel_product":"slack", "channel_context":{"user_email":"sample@freshservice.com", "channel_id":7839866231326566167, "channel_type":"SLACK", "account_id":610000854, "request_id":"39f5f814-68e6-419f-954e-91af3882e359", "portal_id":797, "recieved_at":1629201991275, "fs_request_id":"6412fef6-c0cd-9612-a88b-5cb82ac5787f", "user_id":9968, "event_type":"app_mention", "channel_message_id":"1629201990.000500", "channel_thread_id": nil, "group_id":7839866231326582371, "scope":"GROUP"}, "responses":[{"message_id":"f16efee2-e247-4c41-8ae9-5d80defd603d", "trace_id":"a9159936-32cb-4531-b236-9a82f31e7c10", "intent_type":"unknown", "intent_meta":{}}], "id":"slack"}.with_indifferent_access
  end

  def hybrid_intent_params
    {"product":"freshservice", "advice_callback_url":"https://cb39632864f0.ngrok.io/answer_bot/freddy/slack/intent", "account_id":"1", "group_id":"1000001468", "query_text":"need adobe", "query_text_locale":"en", "intent_preferences":{"smalltalk_enabled":true, "solution_articles_enabled":true, "solution_articles_include_private":true, "solution_articles_size":10, "hybrid_response_size":10, "service_items_enabled":true, "hybrid_response_enabled": true, "service_items_include_private":true, "service_items_size":10, "static_actions_enabled":true, "static_action_classes":%w[fservice_agent_actions fservice_requester_actions], "canned_responses_enabled":false, "canned_responses_size":3, "include_solution_article_description":true, "include_service_item_description":true}, "conversation_id":"e2ece2bd-0ad1-4fd1-a960-1c85de698b0d", "message_id":"1619234658.000500", "channel_type":"chat", "channel_product":"slack", "channel_context":{"user_email":"sample@freshservice.com", "channel_id":1234, "channel_type":"SLACK", "account_id":26385, "request_id":"53dead53-292d-42f3-92e6-26a0a8aa0911", "portal_id":1000001468, "recieved_at":1619214860329, "fs_request_id":"950e3f1d-99a0-4d58-b103-11d021b02000", "user_id":1, "event_type":"app_mention", "channel_message_id":"1619234658.000500", "channel_thread_id":"1619234382.000400", "group_id":1101}, "responses":[{"message_id":"9a4ba763-1b9a-4ceb-9fc2-e4f9b015f76b", "trace_id":"c9e74805-22c9-461a-bc63-df590fac4fb4", "intent_type":"hybrid", "intent_meta":{"hybrid":[{"id_at_source":"1", "source_product":"freshservice", "locale":"en", "title_text":"Adobe Illustrator CC", "short_description_text":"Request for Adobe Illustrator CC", "description_text":"description", "links":["https://suryabot-test.freshgame.com/support/catalog/items/33"], "document_type": "service_items"}, {"id_at_source":"1", "source_product":"freshservice", "locale":"en", "title_text":"Printer issues", "description_text":" Printer issues ", "description_html":"<p>Printer issues</p>", "document_type": "solution_articles"}]}}], "id":"slack"}.with_indifferent_access
  end
  # rubocop:enable  Layout/SpaceAfterComma, Style/WordArray

  context 'when intent_type is solution_articles' do
    it 'calls the solution articles handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent).to receive(:call).and_return('solution success')
      expect(ServiceBot::FreddyCallbackHandlers::Slack::AppMention.new(params: solution_params).call).to eq('solution success')
    end
  end

  context 'when intent_type is service_items' do
    it 'calls the service items handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::ServiceItemsIntent).to receive(:call).and_return('service item success')
      expect(ServiceBot::FreddyCallbackHandlers::Slack::AppMention.new(params: service_item_params).call).to eq('service item success')
    end
  end

  context 'when intent_type is unknown' do
    it 'calls the cant find anything handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent).to receive(:call).and_return('unknown intent success')
      expect(ServiceBot::FreddyCallbackHandlers::Slack::AppMention.new(params: unknown_intent_params).call).to eq('unknown intent success')
    end
  end

  context 'when intent_type is hybrid' do
    it 'calls the  hybrid intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent).to receive(:call).and_return('hybrid intent success')
      expect(ServiceBot::FreddyCallbackHandlers::Slack::AppMention.new(params: hybrid_intent_params).call).to eq('hybrid intent success')
    end
  end
  context 'when intent type is loading' do
    it 'calls the Loading intent handler' do
      params = ActionController::Parameters.new(
        responses: [{
          message_id: '153ab84e-5d6c-4c57-837b-e1641d5132c4',
          trace_id: '768ca125-e335-4983-902d-f85fbba3f799',
          intent_type: 'loading'
        }]
      )
      allow(ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent).to receive(:new).with(params: params).and_return(double('LoadingDouble', call: 'LoadingDouble'))
      expect(ServiceBot::FreddyCallbackHandlers::Slack::AppMention.new(params: params).call).to eq('LoadingDouble')
    end
  end

  context 'when intent_type is solution_articles and multi modal support is enabled' do
    it 'calls the solution articles handler and process the attachment summary' do
      allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
      app_mention = ServiceBot::FreddyCallbackHandlers::Slack::AppMention.new(params: solution_params)
      allow(app_mention).to receive(:handle_attachment_processing_status).and_call_original
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent).to receive(:call).and_return('solution success')
      result = app_mention.call
      expect(result).to eq('solution success')
      expect(app_mention).to have_received(:handle_attachment_processing_status)
    end
  end

  context 'when mee_slack_auto_ticket_creation is enabled' do
    it 'calls GroupThreadTicketCreator and AutoTicketReplyCreator' do
      allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
      group_thread_creator = double('GroupThreadTicketCreator', call: true)
      auto_ticket_reply_creator = double('AutoTicketReplyCreator', call: true)
      allow(ServiceBot::Services::GroupThreadTicketCreator).to receive(:new).and_return(group_thread_creator)
      allow(ServiceBot::Services::AutoTicketReplyCreator).to receive(:new).and_return(auto_ticket_reply_creator)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent).to receive(:call).and_return('success')

      ServiceBot::FreddyCallbackHandlers::Slack::AppMention.new(params: solution_params).call

      expect(ServiceBot::Services::GroupThreadTicketCreator).to have_received(:new).with(params: solution_params)
      expect(ServiceBot::Services::AutoTicketReplyCreator).to have_received(:new).with(params: solution_params)
      expect(group_thread_creator).to have_received(:call)
      expect(auto_ticket_reply_creator).to have_received(:call)
    end
  end

  context 'when mee_slack_auto_ticket_creation is disabled' do
    it 'does not call GroupThreadTicketCreator or AutoTicketReplyCreator' do
      allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(false)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent).to receive(:call).and_return('success')

      expect(ServiceBot::Services::GroupThreadTicketCreator).not_to receive(:new)
      expect(ServiceBot::Services::AutoTicketReplyCreator).not_to receive(:new)

      ServiceBot::FreddyCallbackHandlers::Slack::AppMention.new(params: solution_params).call
    end
  end
end
