# frozen_string_literal: true

require 'spec_helper'
require_relative '../group_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default do
  include GroupParamsHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
  end

  def expected_cant_find_anything_payload
    { is_markdown: false, body: { 'SLACK' => { 'text' => "Sorry, I couldn't find anything. I'll let a human help you on this one.", 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => "Sorry, I couldn't find anything. I'll let a human help you on this one." } }] } }, realm: 'slack', realm_thread_id: '1633336726.000800', realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }
  end

  def raise_incident_payload
    { is_markdown: false, visible_to: User.current.email, body: { 'SLACK' => { 'text' => "I’ll let a human help you on this one as soon as the ticket is raised", 'blocks' => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "I’ll let a human help you on this one as soon as the ticket is raised" } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Raise a Ticket" }, "value" => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":7839866231326592759,\"parent_thread_id\":\"1633336726.000800\",\"trace_id\":\"5b7f7c97-546a-4015-be87-bf35c5f7a020\",\"query_text\":\" group scope\",\"is_helpful\":false,\"ask_feedback\":null,\"conversation_id\":\"ce6341dc-8f72-44e8-990d-5c86c16db69b\",\"ext_channel_id\":null,\"channel_unique_id\":\"ABCD1234\"}", "action_id" => "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP" }] }] } }, realm: "slack", realm_thread_id: "1633336726.000800", realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }.with_indifferent_access
  end

  def conversation_support_cant_find_anything_payload
    { is_markdown: false, body: { 'SLACK' => { 'text' => I18n.t('answer_bot.templates.raise_a_ticket_message'), 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => I18n.t('answer_bot.templates.raise_a_ticket_message') } }] } }, realm: 'slack', realm_thread_id: '1633336726.000800', realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }
  end

  def attachment_found_response
    { is_markdown: false, body: { 'SLACK' => { 'text' => 'I am not equipped to process attachments yet. Could you please describe the details so I can assist you better.', 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => 'I am not equipped to process attachments yet. Could you please describe the details so I can assist you better.' } }] } }, realm: 'slack', realm_thread_id: '1633336726.000800', realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }
  end

  def policy_violation_response
    { is_markdown: false, body: { 'SLACK' => { 'text' => I18n.t('answer_bot.templates.policy_violation'), 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => I18n.t('answer_bot.templates.policy_violation') } }] } }, realm: 'slack', realm_thread_id: '1633336726.000800', realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }
  end

  context 'when chatgpt  and conversational_support_in_slack_channel are not enabled' do
    context 'when intent type is unknown' do
      it 'calls default handler' do
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_cant_find_anything_payload).and_return(double('PostMessage', call: 'success'))
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'unknown'))
        response_not_found.call
        expect(response_not_found.send(:raise_incident_payload).with_indifferent_access).to eq(raise_incident_payload)
      end
    end

    context 'when intent type is gibberish' do
      it 'calls default handler' do
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_cant_find_anything_payload).and_return(double('PostMessage', call: 'success'))
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'gibberish'))
        response_not_found.call
        expect(response_not_found.send(:raise_incident_payload).with_indifferent_access).to eq(raise_incident_payload)
      end
    end

    context 'when intent type is error' do
      it 'calls default handler' do
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_cant_find_anything_payload).and_return(double('PostMessage', call: 'success'))
        feedback_controls_payload = { is_markdown: false, visible_to: User.current.email, body: { 'SLACK' => { 'text' => "I’ll let a human help you on this one as soon as the ticket is raised", 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => "I’ll let a human help you on this one as soon as the ticket is raised" } }, { 'type' => 'actions', 'elements' => [{ 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => 'Raise a Ticket' }, 'value' => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":7839866231326592759,\"parent_thread_id\":\"1633336726.000800\",\"trace_id\":\"5b7f7c97-546a-4015-be87-bf35c5f7a020\",\"query_text\":\" group scope\",\"is_helpful\":false,\"ask_feedback\":null,\"conversation_id\":\"ce6341dc-8f72-44e8-990d-5c86c16db69b\",\"ext_channel_id\":null,\"channel_unique_id\":\"ABCD1234\"}", 'action_id' => 'FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP' }] }] } }, realm: 'slack', realm_thread_id: '1633336726.000800', realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }
        expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: feedback_controls_payload).once
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'error'))
        response_not_found.call
        expect(response_not_found.send(:raise_incident_payload).with_indifferent_access).to eq(raise_incident_payload)
      end

      it 'post cant find anything message, feedback control payload successfully to channels' do
        Sidekiq::Testing.inline! do
          stub_api_response
          expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double('PostMessage', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'error')).call
        end
      end
    end
  end

  context 'when multiturn_support_in_slack_channel is disabled' do
    context 'when chatgpt is enabled and conversational_support_in_slack_channel is enabled' do
      it 'post raise button in channel' do
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(false)
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: conversation_support_cant_find_anything_payload).and_return(double('PostMessage', call: 'success'))
        subject = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'error'))
        allow(subject).to receive(:conv_summary_from_freddy).and_call_original
        subject.call
        expect(subject).to have_received(:conv_summary_from_freddy).once
        expect(ServiceBot::Freddy::ConvSummary).to have_received(:new).with(params: group_params(intent_type: 'error')).once
      end
    end
  end

  context 'when multiturn_support_in_slack_channel is enabled and status is follow up' do
    it 'does not post raise button in channel' do
      allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow(ServiceBot::ExperienceHandler::PostAsyncMessageWorker).to receive(:new).and_return(double('PostAsyncMessageWorker', call: [])).never
      ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'error', status: 'FOLLOWUP_FOR_INTENT_DETECTION')).call
    end
  end

  context 'when message and hide_feedback_buttons are passed in the params' do
    it 'does not post raise button in channel' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      expect(ServiceBot::ExperienceHandler::PostAsyncMessageWorker).to receive(:new).and_return(double('PostAsyncMessageWorker', call: [])).never
      ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'error').merge({ hide_feedback_buttons: true, message: 'test message' })).call
    end
  end

  context 'when status is ATTACHMENT_NOT_SUPPORTED' do
    it 'post attachment found error message' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: attachment_found_response).and_return(double('PostMessage', call: 'success'))
      ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'unknown', status: 'ATTACHMENT_NOT_SUPPORTED')).call
    end

    it 'does not post raise button in channel' do
      expect(ServiceBot::ExperienceHandler::PostAsyncMessageWorker).to receive(:new).and_return(double('PostAsyncMessageWorker', call: [])).never
      ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'unknown', status: 'ATTACHMENT_NOT_SUPPORTED')).call
    end
  end

  context 'when status is ATTACHMENT_SIZE_EXCEEDED' do
    it 'shows the respective error message' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'error', status: 'ATTACHMENT_SIZE_EXCEEDED'))
      response_not_found.call
      message = response_not_found.send(:cant_find_anything_message)
      expect(message).to eq(I18n.t('answer_bot.templates.attachment_size_exceeded'))
    end
  end

  context 'when status is FOLLOWUP_FOR_INTENT_DETECTION' do
    it 'posts feedback buttons' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'error', status: 'FOLLOWUP_FOR_INTENT_DETECTION'))
      response_not_found.call
      actual_payload = response_not_found.send(:feedback_buttons_payload).deep_stringify_keys
      expected_payload = feedback_with_button.deep_stringify_keys
      expect(actual_payload["body"]).to eq(expected_payload["body"])
      expect(actual_payload["realm"]).to eq(expected_payload["realm"])
      expect(actual_payload["reference_id"]).to eq(expected_payload["reference_id"])
      expect(actual_payload["group_id"]).to eq(expected_payload["group_id"])
    end
  end
  context 'when status is policy violation' do
    it 'calls the policy violation message' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: policy_violation_response).and_return(double('PostMessage', call: 'success'))
      response = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'unknown', nlu_intent: 'unknown', status: 'RESPONSIBLE_AI_POLICY_VIOLATION'))
      response.call
    end
  end
  context 'when chatgpt is enabled' do
    it 'returns raise_ticket_or_live_agent message when live handover is enabled' do
      subject = described_class.new(params: group_params(intent_type: 'error'))

      allow(subject).to receive(:chatgpt_enabled?).and_return(true)
      allow(Account.current).to receive(:mee_agent_live_handover?).and_return(true)

      message = subject.send(:cant_find_anything_message)
      expect(message).to eq(I18n.t('answer_bot.templates.raise_ticket_or_live_agent'))
    end

    it 'returns raise_a_ticket_message when live handover is disabled' do
      subject = described_class.new(params: group_params(intent_type: 'error'))

      allow(subject).to receive(:chatgpt_enabled?).and_return(true)
      allow(Account.current).to receive(:mee_agent_live_handover?).and_return(false)

      message = subject.send(:cant_find_anything_message)
      expect(message).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
    end
  end
  context 'when slack_group_streaming is enabled' do
    it 'uses streaming handler to post cant find anything message' do
      allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
      response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'unknown'))
      expect(response_not_found).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
      allow(SidekiqWorker).to receive(:enqueue)
      response_not_found.call
    end

    it 'uses streaming handler for policy violation message' do
      allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
      response = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'unknown', nlu_intent: 'unknown', status: 'RESPONSIBLE_AI_POLICY_VIOLATION'))
      expect(response).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
      response.call
    end
  end

  describe '#cant_find_anything_payload' do
    include TicketHelper

    context 'when va_auto_incident_creation_enabled and auto_ticket present' do
      it 'returns auto_incident_payload' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(false)
        ticket = create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id)
        handler = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'unknown'))
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(handler).to receive(:auto_ticket).and_return(ticket)

        payload = handler.send(:cant_find_anything_payload)
        expect(payload[:body]['SLACK']['text']).to include(I18n.t('answer_bot.slack.ticket_already_created_unknown'))
      end

      it 'uses channel_context when slack_group_streaming is enabled' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        ticket = create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id)
        handler = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'unknown'))
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(handler).to receive(:auto_ticket).and_return(ticket)
        allow(handler).to receive(:channel_context).and_call_original

        handler.send(:cant_find_anything_payload)
        expect(handler).to have_received(:channel_context)
      end
    end

    context 'when va_auto_incident_creation_enabled is false or auto_ticket is nil' do
      it 'returns simple_message_payload' do
        handler = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default.new(params: group_params(intent_type: 'unknown'))
        allow(handler).to receive(:va_auto_incident_creation_enabled?).and_return(false)

        payload = handler.send(:cant_find_anything_payload)
        expect(payload[:body]['SLACK']['text']).to eq(I18n.t('integrations.slack_template.cant_find_anything'))
      end
    end
  end
end
