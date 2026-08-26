# frozen_string_literal: true

require 'spec_helper'
require_relative 'group_params_helpers'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group do
  include GroupParamsHelper

  def output_payload
    {
      is_markdown: false,
      body: {
        SLACK: {
          text: "Sorry, I couldn't find anything. I'll let a human help you on this one.",
          blocks: [
            {
              type: "section",
              text: {
                type: "plain_text",
                text: "Sorry, I couldn't find anything. I'll let a human help you on this one.",
                emoji: true
              }
            }
          ]
        }
      },
      realm: "slack",
      realm_thread_id: "1633336726.000800",
      realm_workspace_id: "ABCD1234",
      group_id: 7839866231326592759
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when in enterprise plan' do
      it 'posts message to Slack when intent type is gibberish' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
        group = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group.new(params: group_params(intent_type: 'gibberish'))
        group.call
        expect(group.intent_type).to eq("gibberish")
      end

      it 'posts message to Slack when intent type is unknown' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
        group = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group.new(params: group_params(intent_type: 'unknown'))
        group.call
        expect(group.intent_type).to eq('keyword')
      end
    end

    context 'when handle_agent_handover returns true' do
      it 'returns early without posting any message' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)

        # Stub handle_agent_handover to simulate an active agent handover
        group = described_class.new(params: group_params(intent_type: 'unknown'))
        allow(group).to receive(:handle_agent_handover).with('channel', anything).and_return(true)

        # Ensure no message gets posted when it returns early
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
        expect(group.call).to be_nil
      end
    end

    context 'when in lower plan' do
      it 'sends lower plan message' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
        group = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group.new(params: group_params)
        expect(group.call).to eq('success')
      end
    end
  end

  describe '#message_received event' do
    it 'skips posting unknown intent response to channel for level one' do
      I18n.locale = 'en'
      @agent.make_current
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).never
      params = group_params(event_type: 'message_received')
      params[:channel_context][:channel_thread_id] = params[:channel_context][:channel_message_id]
      group = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group.new(params: params)
      group.call
    end

    context 'when mee_va_unknown_message_drop_enabled? is enabled' do
      it 'drops message without checking va_auto_incident_creation?' do
        @agent.make_current
        params = group_params(event_type: 'message_received', status: 'QUERY_BY_OTHER_USER')

        allow_any_instance_of(Account).to receive(:mee_va_unknown_message_drop_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)

        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

        group = described_class.new(params: params)
        expect(group.call).to be_nil
      end
    end

    context 'when multiturn_support_in_slack_channel? is disabled' do
      context 'when requesting messages from a thread' do
        it 'posts unknown intent response for level two' do
          I18n.locale = 'en'
          @agent.make_current
          allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(false)
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          raise_incident_payload = { is_markdown: false, visible_to: "sample@freshservice.com", body: { "SLACK" => { "text" => "I’ll let a human help you on this one as soon as the ticket is raised", "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "I’ll let a human help you on this one as soon as the ticket is raised" } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Raise a Ticket" }, "value" => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":7839866231326592759,\"parent_thread_id\":\"1633336726.000800\",\"trace_id\":\"5b7f7c97-546a-4015-be87-bf35c5f7a020\",\"query_text\":\" group scope\",\"is_helpful\":false,\"ask_feedback\":null,\"conversation_id\":\"ce6341dc-8f72-44e8-990d-5c86c16db69b\",\"ext_channel_id\":null,\"channel_unique_id\":\"ABCD1234\"}", "action_id" => "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP" }] }] } }, realm: "slack", realm_thread_id: "1633336726.000800", realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: 7839866231326592759 }
          expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: raise_incident_payload).once
          expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))
          group_params = group_params(event_type: 'message_received', solution_articles_enabled: true, service_items_enabled: false)
          group_params[:channel_thread_id] = 123
          group = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group.new(params: group_params)
          group.call
        end
      end
    end

    context 'when multiturn_support_in_slack_channel? is enabled' do
      context 'when status is FOLLOWUP_FOR_INTENT_DETECTION' do
        it 'should call Default intent handler' do
          @agent.make_current
          allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
          expect(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default).to receive(:new).and_return(double('Default', call: [])).once
          ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group.new(params: group_params(event_type: 'message_received', solution_articles_enabled: true, service_items_enabled: false, status: 'FOLLOWUP_FOR_INTENT_DETECTION')).call
        end
      end
    end

    context 'when Gen AI is enabled and status is ATTACHMENT_NOT_SUPPORTED' do
      it 'drops message' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).never
        expect(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group.new(params: group_params(event_type: 'message_received', solution_articles_enabled: true, service_items_enabled: false, status: 'ATTACHMENT_NOT_SUPPORTED')).call).to be nil
      end
    end

    context 'when status is QUERY_BY_OTHER_USER' do
      it 'drops the message' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).never
        expect(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group.new(params: group_params(solution_articles_enabled: true, service_items_enabled: false, status: 'QUERY_BY_OTHER_USER')).call).to be nil
      end
    end

    context 'when status is NO_CONVERSATION_FOUND' do
      it 'drops the message' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).never
        expect(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group.new(params: group_params(solution_articles_enabled: true, service_items_enabled: false, status: 'NO_CONVERSATION_FOUND')).call).to be nil
      end
    end

    context 'when status is DEACTIVATED_CONVERSATION' do
      it 'drops the message' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).never
        expect(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group.new(params: group_params(solution_articles_enabled: true, service_items_enabled: false, status: 'DEACTIVATED_CONVERSATION')).call).to be nil
      end
    end

    context 'when mee_slack_group_streaming is enabled' do
      it 'bypasses drop_message logic and posts to handler' do
        @agent.make_current
        allow(Account.current).to receive(:mee_slack_group_streaming?).and_return(true)
        allow(Account.current).to receive(:virtual_agent_with_esm?).and_return(true)
        params = group_params(event_type: 'message_received')
        params[:channel_context][:channel_thread_id] = params[:channel_context][:channel_message_id]
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group::Default).to receive(:call).once
        ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Group.new(params: params).call
      end
    end
  end

  before do
    allow_any_instance_of(Account).to receive(:va_auto_incident_creation?).and_return(false)
    allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
  end

  describe '#intent_type' do
    context 'when va_auto_incident_creation is enabled' do
      it 'returns "unknown"' do
        @agent.make_current
        current_workspace = instance_double(ServiceBot::Slack::CurrentWorkspace, configs: { auto_incident_creation: true }.with_indifferent_access)
        allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).and_return(current_workspace)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_auto_incident_creation?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_channel_form_filling_disabled?).and_return(true)
        params = group_params(solution_articles_enabled: true, service_items_enabled: false, status: 'DEACTIVATED_CONVERSATION')
        params[:channel_context][:group_whitelist_state] = 1
        group_obj = described_class.new(params: params)
        expect(group_obj.intent_type).to eq('unknown')
      end
    end

    context 'when intent is "unknown"' do
      it 'returns nlu_intent' do
        @agent.make_current
        group_obj = described_class.new(params: group_params(solution_articles_enabled: true, service_items_enabled: false, status: 'DEACTIVATED_CONVERSATION'))
        expect(group_obj.intent_type).to eq('keyword')
      end
    end

    context 'for any other intents' do
      it 'returns the intent' do
        @agent.make_current
        group_obj = described_class.new(params: group_params(intent_type: 'SA', solution_articles_enabled: true, service_items_enabled: false, status: 'DEACTIVATED_CONVERSATION'))
        expect(group_obj.intent_type).to eq('SA')
      end
    end
  end
end
