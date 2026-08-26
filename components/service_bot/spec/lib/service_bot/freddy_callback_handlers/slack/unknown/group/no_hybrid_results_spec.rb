# frozen_string_literal: true

require 'spec_helper'
require_relative '../group_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoHybridResults do
  include GroupParamsHelper

  def cant_find_anything_response
    { is_markdown: false, body: { "SLACK" => { "text" => "No relevant results found", "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "No relevant results found" } }] } }, realm: "slack", realm_thread_id: "1633336726.000800", realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }.with_indifferent_access
  end

  def raise_incident_payload(options = {})
    { is_markdown: false, visible_to: User.current.email, body: { "SLACK" => { "text" => "Would you like to try below options?", "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "Would you like to try below options?" } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "text" => "Search on portal ↗️", "emoji" => true }, "url" => "https://localhost.freshgenie.com/support/search?conversation_id=#{options[:conversation_id]}&term=+group+scope&trace_id=5b7f7c97-546a-4015-be87-bf35c5f7a020" }, { "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Raise a Ticket" }, "value" => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":7839866231326592759,\"parent_thread_id\":\"1633336726.000800\",\"trace_id\":\"5b7f7c97-546a-4015-be87-bf35c5f7a020\",\"query_text\":\" group scope\",\"is_helpful\":false,\"ask_feedback\":null,\"conversation_id\":\"#{options[:conversation_id]}\",\"ext_channel_id\":null,\"channel_unique_id\":\"ABCD1234\"}", "action_id" => "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP" }] }] } }, realm: "slack", realm_thread_id: "1633336726.000800", realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }.with_indifferent_access
  end

  before { @agent.make_current }
  context 'when intent type is hybrid' do
    it 'calls no hybrid results handler and only search on portal flag is true' do
      stub_api_response
      @agent.make_current
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      allow(SidekiqWorker).to receive(:enqueue)
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoHybridResults.new(params: group_params(intent_type: 'unknown'))
      response_not_found.call
      expect(SidekiqWorker).to have_received(:enqueue).with(
        ServiceBot::ExperienceHandler::PostAsyncMessageWorker,
        hash_including(params: hash_including(realm: 'slack', reference_id: nil, group_id: 7839866231326592759))
      ).once
      expect(response_not_found.send(:cant_find_anything_payload).deep_stringify_keys).to eq(cant_find_anything_response.deep_stringify_keys)
      expect(response_not_found.send(:feedback_controls_payload).deep_stringify_keys).to eq(raise_incident_payload({ conversation_id: group_params[:conversation_id] }).deep_stringify_keys)
    end

    it 'post cant find anything message, feedback control payload successfully to channels' do
      Sidekiq::Testing.inline! do
        stub_api_response
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoHybridResults.new(params: group_params(intent_type: 'unknown'))
        save_count = 0
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) do
          save_count = save_count + 1
        end
        response_not_found.call
        expect(save_count).to eq(2)
      end
    end
    describe '#message' do
      let(:handler) { described_class.new(params: group_params(intent_type: 'unknown')) }

      before do
        allow(I18n).to receive(:t).and_return('translated_text')
      end

      it 'returns raise_ticket_or_live_agent when agent handover is enabled' do
        allow(Account).to receive_message_chain(:current, :mee_agent_live_handover?).and_return(true)

        result = handler.send(:message)

        expect(result).to eq('translated_text')
        expect(I18n).to have_received(:t).with('answer_bot.templates.raise_ticket_or_live_agent')
      end

      it 'returns no_relevant_results when agent handover is disabled' do
        allow(Account).to receive_message_chain(:current, :mee_agent_live_handover?).and_return(false)

        result = handler.send(:message)

        expect(result).to eq('translated_text')
        expect(I18n).to have_received(:t).with('answer_bot.templates.no_relevant_results')
      end
    end
  end

  context 'when slack_group_streaming is enabled' do
    it 'uses streaming handler to post cant find anything message' do
      allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoHybridResults.new(params: group_params(intent_type: 'unknown'))
      expect(response_not_found).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
      allow(SidekiqWorker).to receive(:enqueue)
      response_not_found.call
    end
  end

  describe '#cant_find_anything_payload' do
    include TicketHelper

    before_all do
      @agent.make_current
    end

    context 'when va_auto_incident_creation_enabled and auto_ticket present' do
      it 'returns auto_incident_payload' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(false)
        ticket = create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id)
        handler = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoHybridResults.new(params: group_params(intent_type: 'unknown'))
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(handler).to receive(:auto_ticket).and_return(ticket)

        payload = handler.send(:cant_find_anything_payload)
        expect(payload[:body]['SLACK']['text']).to include(I18n.t('answer_bot.slack.ticket_already_created_unknown'))
      end

      it 'uses channel_context when slack_group_streaming is enabled' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        ticket = create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id)
        handler = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoHybridResults.new(params: group_params(intent_type: 'unknown'))
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(handler).to receive(:auto_ticket).and_return(ticket)
        allow(handler).to receive(:channel_context).and_call_original

        handler.send(:cant_find_anything_payload)
        expect(handler).to have_received(:channel_context)
      end
    end

    context 'when va_auto_incident_creation_enabled is false or auto_ticket is nil' do
      it 'returns simple_message_payload' do
        handler = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::NoHybridResults.new(params: group_params(intent_type: 'unknown'))
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(false)

        payload = handler.send(:cant_find_anything_payload)
        expect(payload[:body]['SLACK']['text']).to eq(I18n.t('answer_bot.templates.no_relevant_results'))
      end
    end
  end
end
