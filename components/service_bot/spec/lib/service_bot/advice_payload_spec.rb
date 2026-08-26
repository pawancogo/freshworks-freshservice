# frozen_string_literal: true

require 'spec_helper'
require_relative 'experience_handler/slack/ask_advice_helper.rb'
RSpec.describe ServiceBot::AdvicePayload do
  include AskAdviceHelper

  before { @agent.make_current }
  describe 'when channel type is SLACK' do
    context 'when search service item button is clicked' do
      it 'responds with freddy advice payload with service_items_enabled' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call).once
        freddy_advice_payload = ServiceBot::AdvicePayload.new(params: payload(action_id: 'FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_DM', value: dm_scope_button_value(freddy_ui_action: 'search_service_item'))).call
        expected_values = {intent_preferences: {:static_action_classes => ["fservice_requester_actions"], "solution_articles_enabled" => false, "service_items_enabled" => true, "static_actions_enabled" => false, "smalltalk_enabled" => false}, conversation_id: "0c48141d", channel_type: :chat, channel_product: "SLACK", channel_context: {event_type: 'message_received', scope: "DM", channel_type: "SLACK", channel_id: 1569, markdown_text: nil, user_email: User.current.email, intent_preferences: {"solution_articles_enabled" => false, "service_items_enabled" => true}}, ui_action: "more_service_items", excluded_ids: [1, 2, 3], message_id: "214fa05d"}
        expect(freddy_advice_payload).to eq(expected_values)
      end
    end

    context 'when more service item button is clicked' do
      it 'responds with freddy advice payload with service_items_enabled' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call).once
        freddy_advice_payload = ServiceBot::AdvicePayload.new(params: payload(action_id: 'FS_SERVICE_BOT_MORE_SERVICE_ITEMS_IN_DM', value: dm_scope_button_value(freddy_ui_action: 'search_service_item'))).call
        expected_values = { intent_preferences: { :static_action_classes => ["fservice_requester_actions"], "solution_articles_enabled" => false, "service_items_enabled" => true, "static_actions_enabled" => false, "smalltalk_enabled" => false }, conversation_id: "0c48141d", channel_type: :chat, channel_product: "SLACK", channel_context: { event_type: "message_received", scope: "DM", channel_type: "SLACK", channel_id: 1569, markdown_text: nil, intent_preferences: { "solution_articles_enabled" => false, "service_items_enabled" => true }, user_email: User.current.email }, ui_action: "more_service_items", excluded_ids: [1, 2, 3], message_id: "214fa05d" }
        expect(freddy_advice_payload).to eq(expected_values)
      end
    end

    context 'when search solution article button is clicked' do
      it 'responds with freddy advice payload with solution_articles_enabled' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call).once
        freddy_advice_payload = ServiceBot::AdvicePayload.new(params: payload(action_id: 'FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_DM', value: dm_scope_button_value(freddy_ui_action: 'search_solution_article'))).call
        expected_values = { intent_preferences: { :static_action_classes => ["fservice_requester_actions"], "solution_articles_enabled" => true, "service_items_enabled" => false, "static_actions_enabled" => false, "smalltalk_enabled" => false }, conversation_id: "0c48141d", channel_type: :chat, channel_product: "SLACK", channel_context: { event_type: "message_received", scope: "DM", channel_type: "SLACK", channel_id: 1569, markdown_text: nil, intent_preferences: { "solution_articles_enabled" => true, "service_items_enabled" => false }, user_email: User.current.email }, ui_action: "more_solution_articles", excluded_ids: [1, 2, 3], message_id: "214fa05d" }
        expect(freddy_advice_payload).to eq(expected_values)
      end
    end

    context 'when more solution articles button is clicked in group scope' do
      it 'responds with freddy advice payload with solution_articles_enabled' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call).once
        freddy_advice_payload = ServiceBot::AdvicePayload.new(params: payload(action_id: 'FS_SERVICE_BOT_MORE_SOLUTION_ARTICLES_IN_GROUP', value: group_scope_button_value(freddy_ui_action: 'search_solution_article'), scope: 'GROUP')).call
        expected_values = { intent_preferences: { :static_action_classes => ["fservice_requester_actions"], "solution_articles_enabled" => true, "service_items_enabled" => false, "static_actions_enabled" => false, "smalltalk_enabled" => false }, conversation_id: "0c48141d", channel_type: :chat, channel_product: "SLACK", channel_context: { event_type: "app_mention", scope: "GROUP", channel_type: "SLACK", channel_id: 1569, markdown_text: nil, group_id: 12, channel_message_id: "111231", intent_preferences: { "solution_articles_enabled" => true, "service_items_enabled" => false }, user_email: User.current.email }, ui_action: "more_solution_articles", excluded_ids: [1, 2, 3], message_id: "214fa05d" }
        expect(freddy_advice_payload).to eq(expected_values)
      end
    end
  end

  describe 'when channel type is Msteams' do
    context 'when search service item button is clicked' do
      it 'responds with freddy advice payload with service_items_enabled' do
        expect_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call).once
        freddy_advice_payload = ServiceBot::AdvicePayload.new(params: teams_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_SEARCH_SERVICE_ITEMS_IN_GROUP', freddy_ui_action: 'search_service_item', scope: 'GROUP', group_id: '124')).call
        expected_values = { intent_preferences: { :static_action_classes => ["fservice_requester_actions"], "solution_articles_enabled" => false, "service_items_enabled" => true, "static_actions_enabled" => false, "smalltalk_enabled" => false }, conversation_id: "1234", channel_type: :chat, channel_product: "MS_TEAMS", channel_context: { event_type: 'message_received', scope: "GROUP", channel_type: "MS_TEAMS", channel_id: "1234", markdown_text: nil, group_id: "124", channel_message_id: "1682572870834", intent_preferences: { "solution_articles_enabled" => false, "service_items_enabled" => true }, user_email: User.current.email }, ui_action: "search_service_item", excluded_ids: nil, message_id: "1234" }
        expect(freddy_advice_payload).to eq(expected_values)
      end
    end

    context 'when more service item button is clicked' do
      it 'responds with freddy advice payload with service_items_enabled' do
        expect_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call).once
        freddy_advice_payload = ServiceBot::AdvicePayload.new(params: teams_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_MORE_SERVICE_ITEMS_IN_DM', freddy_ui_action: 'search_service_item', excluded_ids: [1, 2, 3])).call
        expected_values = { intent_preferences: { :static_action_classes => ["fservice_requester_actions"], "solution_articles_enabled" => false, "service_items_enabled" => true, "static_actions_enabled" => false, "smalltalk_enabled" => false }, conversation_id: "1234", channel_type: :chat, channel_product: "MS_TEAMS", channel_context: { event_type: 'message_received', scope: "DM", channel_type: "MS_TEAMS", channel_id: "1234", markdown_text: nil, intent_preferences: { "solution_articles_enabled" => false, "service_items_enabled" => true }, user_email: User.current.email }, ui_action: "more_service_items", excluded_ids: [1, 2, 3], message_id: "1234" }
        expect(freddy_advice_payload).to eq(expected_values)
      end
    end

    context 'when search solution article button is clicked' do
      it 'responds with freddy advice payload with solution_articles_enabled' do
        expect_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call).once
        freddy_advice_payload = ServiceBot::AdvicePayload.new(params: teams_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_SEARCH_SOLUTION_ARTICLES_IN_DM', freddy_ui_action: 'search_solution_article')).call
        expected_values = { intent_preferences: { :static_action_classes => ["fservice_requester_actions"], "solution_articles_enabled" => true, "service_items_enabled" => false, "static_actions_enabled" => false, "smalltalk_enabled" => false }, conversation_id: "1234", channel_type: :chat, channel_product: "MS_TEAMS", channel_context: { event_type: 'message_received', scope: "DM", channel_type: "MS_TEAMS", channel_id: "1234", markdown_text: nil, intent_preferences: { "solution_articles_enabled" => true, "service_items_enabled" => false }, user_email: User.current.email }, ui_action: "search_solution_article", excluded_ids: nil, message_id: "1234" }
        expect(freddy_advice_payload).to eq(expected_values)
      end
    end

    context 'when more solution articles button is clicked' do
      it 'responds with freddy advice payload with solution_articles_enabled' do
        expect_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call).once
        freddy_advice_payload = ServiceBot::AdvicePayload.new(params: teams_payload(action_id: 'FS_SERVICE_BOT_MSTEAMS_MORE_SOLUTION_ARTICLES_IN_DM', freddy_ui_action: 'search_solution_article')).call
        expected_values = { intent_preferences: { :static_action_classes => ["fservice_requester_actions"], "solution_articles_enabled" => true, "service_items_enabled" => false, "static_actions_enabled" => false, "smalltalk_enabled" => false }, conversation_id: "1234", channel_type: :chat, channel_product: "MS_TEAMS", channel_context: { event_type: 'message_received', scope: "DM", channel_type: "MS_TEAMS", channel_id: "1234", markdown_text: nil, intent_preferences: { "solution_articles_enabled" => true, "service_items_enabled" => false }, user_email: User.current.email }, ui_action: "search_solution_article", excluded_ids: nil, message_id: "1234" }
        expect(freddy_advice_payload).to eq(expected_values)
      end
    end
  end

  def dm_scope_button_value(freddy_ui_action:)
    "{\"trace_id\":\"214fa05d\",\"query_text\":\"adobe indesign\",\"is_helpful\":false,\"excluded_ids\":[1,2,3],\"account_id\":\"2\",\"conversation_id\":\"0c48141d\",\"freddy_ui_action\":\"#{freddy_ui_action}\",\"event_type\":\"message_received\"}"
  end

  def group_scope_button_value(freddy_ui_action:)
    "{\"group_id\":12,\"parent_thread_id\":\"111231\",\"trace_id\":\"214fa05d\",\"query_text\":\"adobe indesign\",\"is_helpful\":false,\"excluded_ids\":[1,2,3],\"account_id\":\"2\",\"conversation_id\":\"0c48141d\",\"freddy_ui_action\":\"#{freddy_ui_action}\", \"event_type\":\"app_mention\"}"
  end
end
