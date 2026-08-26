# frozen_string_literal: true

require 'spec_helper'
require_relative '../group_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoServiceItems do
  include GroupParamsHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
  end

  def cant_find_anything_response
    { is_markdown: false, body: { "SLACK" => { "text" => "No relevant results found", "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "No relevant results found" } }] } }, realm: "slack", realm_thread_id: "1633336726.000800", realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }.with_indifferent_access
  end

  def level_one_feedback_controls
    { is_markdown: false, visible_to: User.current.email, body: { "SLACK" => { "text" => "Would you like to try below options?", "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "Would you like to try below options?" } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Search solution articles" }, "value" => "{\"group_id\":7839866231326592759,\"parent_thread_id\":\"1633336726.000800\",\"trace_id\":\"5b7f7c97-546a-4015-be87-bf35c5f7a020\",\"query_text\":\" group scope\",\"is_helpful\":false,\"conversation_id\":\"ce6341dc-8f72-44e8-990d-5c86c16db69b\",\"freddy_ui_action\":\"search_solution_article\",\"event_type\":\"app_mention\",\"markdown_text\":null}", "action_id" => "FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_GROUP" }, { "type" => "button", "text" => { "type" => "plain_text", "text" => "Search on portal ↗️", "emoji" => true }, "url" => "https://localhost.freshgenie.com/support/search?conversation_id=ce6341dc-8f72-44e8-990d-5c86c16db69b&feedback_property=catalog_items&term=+group+scope&trace_id=5b7f7c97-546a-4015-be87-bf35c5f7a020" }, { "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Raise a Ticket" }, "value" => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":7839866231326592759,\"parent_thread_id\":\"1633336726.000800\",\"trace_id\":\"5b7f7c97-546a-4015-be87-bf35c5f7a020\",\"query_text\":\" group scope\",\"is_helpful\":false,\"ask_feedback\":null,\"conversation_id\":\"ce6341dc-8f72-44e8-990d-5c86c16db69b\",\"ext_channel_id\":null,\"channel_unique_id\":\"ABCD1234\"}", "action_id" => "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP" }] }] } }, realm: "slack", realm_thread_id: "1633336726.000800", realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }.with_indifferent_access
  end

  def level_two_feedback_controls
    { is_markdown: false, visible_to: User.current.email, body: { "SLACK" => { "text" => "Would you like to try below options?", "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "Would you like to try below options?" } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "text" => "Search on portal ↗️", "emoji" => true }, "url" => "https://localhost.freshgenie.com/support/search?conversation_id=ce6341dc-8f72-44e8-990d-5c86c16db69b&feedback_property=catalog_items&term=+group+scope&trace_id=5b7f7c97-546a-4015-be87-bf35c5f7a020" }, { "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Raise a Ticket" }, "value" => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":7839866231326592759,\"parent_thread_id\":\"1633336726.000800\",\"trace_id\":\"5b7f7c97-546a-4015-be87-bf35c5f7a020\",\"query_text\":\" group scope\",\"is_helpful\":false,\"ask_feedback\":null,\"conversation_id\":\"ce6341dc-8f72-44e8-990d-5c86c16db69b\",\"ext_channel_id\":null,\"channel_unique_id\":\"ABCD1234\"}", "action_id" => "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP" }] }] } }, realm: "slack", realm_thread_id: "1633336726.000800", realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }.with_indifferent_access
  end

  def conversation_support_si_respond_not_found
    { is_markdown: false, body: { "SLACK" => { "text" => "I haven't found any relevant service items from my library. Could you please raise a ticket to move forward", "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "I haven't found any relevant service items from my library. Could you please raise a ticket to move forward" } }] } }, realm: "slack", realm_thread_id: "1633336726.000800", realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }
  end

  context 'when intent type is unknown' do
    it 'nlu_intent is service_items for level 1' do
      allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoServiceItems.new(params: group_params(intent_type: 'unknown', nlu_intent: 'service_items'))
      response_not_found.call
      expect(response_not_found.send(:cant_find_anything_payload).with_indifferent_access).to eq(cant_find_anything_response)
      expect(response_not_found.send(:feedback_controls_payload).with_indifferent_access).to eq(level_one_feedback_controls)
    end

    it 'nlu_intent is service_items for level 2' do
      allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoServiceItems.new(params: group_params(intent_type: 'unknown', nlu_intent: 'service_items', solution_articles_enabled: false))
      response_not_found.call
      expect(response_not_found.send(:cant_find_anything_payload).with_indifferent_access).to eq(cant_find_anything_response)
      expect(response_not_found.send(:feedback_controls_payload).with_indifferent_access).to eq(level_two_feedback_controls)
    end

    it 'post cant find anything message, feedback control payload successfully to channels' do
      Sidekiq::Testing.inline! do
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double('PostMessage', call: 'success'))
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoServiceItems.new(params: group_params(intent_type: 'unknown', nlu_intent: 'service_items', solution_articles_enabled: false))
        response_not_found.call
      end
    end
  end

  context 'when chatgpt and conversational_support_in_slack_channel are disabled' do
    context 'when intent type is service_items' do
      it 'after acl no service items are left' do
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
        feedback_controls_payload = { is_markdown: false, visible_to: User.current.email, body: { "SLACK" => { "text" => "Would you like to try below options?", "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "Would you like to try below options?" } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Search solution articles" }, "value" => "{\"group_id\":7839866231326592759,\"parent_thread_id\":\"1633336726.000800\",\"trace_id\":\"5b7f7c97-546a-4015-be87-bf35c5f7a020\",\"query_text\":\" group scope\",\"is_helpful\":false,\"conversation_id\":\"ce6341dc-8f72-44e8-990d-5c86c16db69b\",\"freddy_ui_action\":\"search_solution_article\",\"event_type\":\"app_mention\",\"markdown_text\":null}", "action_id" => "FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_GROUP" }, { "type" => "button", "text" => { "type" => "plain_text", "text" => "Search on portal ↗️", "emoji" => true }, "url" => "https://localhost.freshgenie.com/support/search?conversation_id=ce6341dc-8f72-44e8-990d-5c86c16db69b&feedback_property=catalog_items&term=+group+scope&trace_id=5b7f7c97-546a-4015-be87-bf35c5f7a020" }, { "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Raise a Ticket" }, "value" => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":7839866231326592759,\"parent_thread_id\":\"1633336726.000800\",\"trace_id\":\"5b7f7c97-546a-4015-be87-bf35c5f7a020\",\"query_text\":\" group scope\",\"is_helpful\":false,\"ask_feedback\":null,\"conversation_id\":\"ce6341dc-8f72-44e8-990d-5c86c16db69b\",\"ext_channel_id\":null,\"channel_unique_id\":\"ABCD1234\"}", "action_id" => "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP" }] }] } }, realm: "slack", realm_thread_id: "1633336726.000800", realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }
        expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: feedback_controls_payload).once
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoServiceItems.new(params: group_params(intent_type: 'service_items'))
        response_not_found.call
        expect(response_not_found.send(:cant_find_anything_payload).with_indifferent_access).to eq(cant_find_anything_response)
        expect(response_not_found.send(:feedback_controls_payload).with_indifferent_access).to eq(level_one_feedback_controls)
      end
    end
  end

  context 'when chatgpt and conversational_support_in_slack_channel are enabled' do
    it 'post raise button in channel' do
      allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(true)
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
      subject = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoServiceItems.new(params: group_params(intent_type: 'service_items'))
      allow(subject).to receive(:conv_summary_from_freddy).and_call_original
      Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:freddy]).update(config: { "va_summarize": true })
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: conversation_support_si_respond_not_found).and_return(double('PostMessage', call: 'success'))
      subject.call
      expect(subject).to have_received(:conv_summary_from_freddy).once
      expect(ServiceBot::Freddy::ConvSummary).to have_received(:new).with(params: group_params(intent_type: 'service_items')).once
    end
  end
  context 'when testing message variations based on chatgpt and agent handover flags' do
    let(:handler) { described_class.new(params: group_params(intent_type: 'solution_articles')) }

    before do
      allow(I18n).to receive(:t).and_return('translated_message')
    end

    it 'returns raise_ticket_or_live_agent when chatgpt and agent handover are both enabled' do
      allow(handler).to receive(:chatgpt_enabled?).and_return(true)
      allow(Account).to receive_message_chain(:current, :mee_agent_live_handover?).and_return(true)

      result = handler.send(:message)

      expect(result).to eq('translated_message')
      expect(I18n).to have_received(:t).with('answer_bot.templates.raise_ticket_or_live_agent')
    end

    it 'returns raise_a_ticket_message when chatgpt is enabled but agent handover is disabled' do
      allow(handler).to receive(:chatgpt_enabled?).and_return(true)
      allow(Account).to receive_message_chain(:current, :mee_agent_live_handover?).and_return(false)

      result = handler.send(:message)

      expect(result).to eq('translated_message')
      expect(I18n).to have_received(:t).with('answer_bot.templates.si_intent_unknown_message')
    end

    it 'returns no_relevant_results when chatgpt is disabled' do
      allow(handler).to receive(:chatgpt_enabled?).and_return(false)

      result = handler.send(:message)

      expect(result).to eq('translated_message')
      expect(I18n).to have_received(:t).with('answer_bot.templates.no_relevant_results')
    end
  end

  context 'when slack_group_streaming is enabled' do
    it 'uses streaming handler to post cant find anything message' do
      allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoServiceItems.new(params: group_params(intent_type: 'service_items'))
      expect(response_not_found).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
      allow(SidekiqWorker).to receive(:enqueue)
      response_not_found.call
    end
  end

  describe '#cant_find_anything_payload' do
    include TicketHelper

    context 'when va_auto_incident_creation_enabled and auto_ticket present' do
      it 'returns auto_incident_payload' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(false)
        ticket = create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id)
        handler = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoServiceItems.new(params: group_params(intent_type: 'service_items'))
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(handler).to receive(:auto_ticket).and_return(ticket)

        payload = handler.send(:cant_find_anything_payload)
        expect(payload[:body]['SLACK']['text']).to include(I18n.t('answer_bot.slack.ticket_already_created_unknown'))
      end

      it 'uses channel_context when slack_group_streaming is enabled' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        ticket = create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id)
        handler = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoServiceItems.new(params: group_params(intent_type: 'service_items'))
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(handler).to receive(:auto_ticket).and_return(ticket)
        allow(handler).to receive(:channel_context).and_call_original

        handler.send(:cant_find_anything_payload)
        expect(handler).to have_received(:channel_context)
      end
    end

    context 'when va_auto_incident_creation_enabled is false or auto_ticket is nil' do
      it 'returns simple_message_payload' do
        handler = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoServiceItems.new(params: group_params(intent_type: 'service_items'))
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(false)

        payload = handler.send(:cant_find_anything_payload)
        expect(payload[:body]['SLACK']['text']).to eq(I18n.t('answer_bot.templates.no_relevant_results'))
      end
    end
  end
end
