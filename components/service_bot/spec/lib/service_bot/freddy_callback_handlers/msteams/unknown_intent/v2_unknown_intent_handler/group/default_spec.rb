# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../unknown_intent_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::Default do
  include UnknownIntentParamsHelpers

  context 'when intent type is unknown' do
    it 'nlu intent is unknown in group scope' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', scope: 'GROUP'), scope: 'GROUP')
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      response_not_found.call
      unknown_intent_values = response_not_found.send(:values)
      expect(unknown_intent_values.keys).to eq(%i(feedback_meta feedback_controls message show_ai_disclaimer))
    end
  end

  context 'when  conversational_support_in_msteams_channel? is enabled' do
    context 'when status is FOLLOWUP_FOR_INTENT_DETECTION' do
      it 'does not show raise a ticket button' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        @agent.make_current
        response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: 'FOLLOWUP_FOR_INTENT_DETECTION'), scope: 'GROUP')
        response_not_found.call
        expect(response_not_found.send(:results_not_found_channel_payload)).to eq({ is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "version" => "1.2", "msteams" => { "width" => "Full" }, "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "body" => [{ "type" => "Container", "spacing" => "Default", "items" => [{ "type" => "TextBlock", "wrap" => true, "text" => "Hi", "weight" => "Bolder", "spacing" => "Medium" }, { "type" => "ActionSet", "actions" => [] }], "separator" => true, "minHeight" => "1px", "verticalContentAlignment" => "Bottom" }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "*AI generated content*", "size" => "Small", "horizontalAlignment" => "Right", "isSubtle" => true }] }] }] } } }, realm: "ms_teams", realm_thread_id: nil, group_id: "1234", act_as: "bot" })
      end
    end

    context 'when status is not FOLLOWUP_FOR_INTENT_DETECTION' do
      it 'does show raise a ticket response' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
        @agent.make_current
        response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: ' "FOLLOWUP_INTENT_MAX_TURNS_EXCEEDED"'), scope: 'GROUP')
        allow(response_not_found).to receive(:conv_summary_from_freddy).and_call_original
        response_not_found.call
        expect(response_not_found).to have_received(:conv_summary_from_freddy).once
        expect(ServiceBot::Freddy::ConvSummary).to have_received(:new).with(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: ' "FOLLOWUP_INTENT_MAX_TURNS_EXCEEDED"')).once
        expect(response_not_found.send(:results_not_found_channel_payload)).to eq({ is_markdown: true, body: { 'MS_TEAMS' => { 'type' => 'ADAPTIVE_CARD', 'card_info' => { 'type' => 'AdaptiveCard', 'version' => '1.2', 'msteams' => { 'width' => 'Full' }, '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json', 'body' => [{ 'type' => 'Container', 'spacing' => 'Default', 'items' => [{ 'type' => 'TextBlock', 'wrap' => true, 'text' => I18n.t('answer_bot.templates.raise_a_ticket_message'), 'weight' => 'Bolder', 'spacing' => 'Medium' }, { 'type' => 'ActionSet', 'actions' => [{ 'type' => 'Action.Submit', 'title' => 'Raise a ticket', 'data' => { 'msteams' => { 'type' => 'task/fetch' }, 'trace_id' => nil, 'description' => 'adobe indesign', 'conversation_id' => nil, "channel_unique_id" => nil, 'ask_feedback' => nil, 'is_helpful' => nil, 'action_id' => 'FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_GROUP' } }] }], 'separator' => true, 'minHeight' => '1px', 'verticalContentAlignment' => 'Bottom' }] } } }, realm: 'ms_teams', realm_thread_id: nil, group_id: '1234', act_as: 'bot' })
      end
    end

    context 'when status is ATTACHMENT_NOT_SUPPORTED' do
      it 'shows the respective error message' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
        response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: 'ATTACHMENT_NOT_SUPPORTED'), scope: 'GROUP')
        response_not_found.call
        message = response_not_found.send(:message)
        expect(message).to eq(I18n.t('answer_bot.templates.attachment_found_error_message'))
      end
    end

    context 'when status is ATTACHMENT_SIZE_EXCEEDED' do
      it 'shows the respective error message' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
        response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: 'ATTACHMENT_SIZE_EXCEEDED'), scope: 'GROUP')
        response_not_found.call
        message = response_not_found.send(:message)
        expect(message).to eq(I18n.t('answer_bot.templates.attachment_size_exceeded'))
      end
    end

    context 'when status is not present in payload' do
      it 'follow up check returns false' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::Default.new(params: { responses: [{ intent_type: 'error' }] }, scope: 'GROUP')
        expect(response_not_found.send(:follow_up_required?)).to eq(false)
      end
    end
  end

  context 'when message and hide_feedback_buttons are passed in the params' do
    it 'post item not found message without buttons to DM' do
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
      params = payload(intent: 'unknown', nlu_intent: 'unknown').merge(message: I18n.t('answer_bot.templates.item_not_found'), hide_feedback_buttons: true)
      expected_payload = { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "version" => "1.2", "msteams" => { "width" => "Full" }, "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "body" => [{ "type" => "Container", "spacing" => "Default", "items" => [{ "type" => "TextBlock", "wrap" => true, "text" => "It seems the item does not exist or you might not have permission. Please contact your IT administrator for help.", "weight" => "Bolder", "spacing" => "Medium" }, { "type" => "ActionSet", "actions" => [] }], "separator" => true, "minHeight" => "1px", "verticalContentAlignment" => "Bottom" }, { "type" => "ColumnSet", "columns" => [{ "type" => "Column", "items" => [{ "type" => "TextBlock", "text" => "*AI generated content*", "size" => "Small", "horizontalAlignment" => "Right", "isSubtle" => true }] }] }] } } }, realm: "ms_teams", realm_thread_id: nil, group_id: "1234", act_as: "bot" }
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_payload).and_return(double('PostMessage', call: nil))
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::Default.new(params: params, scope: 'GROUP').call).to be nil
    end
  end

  context 'when virtual_agent_v3 is enabled' do
    context 'when status is FOLLOWUP_FOR_INTENT_DETECTION' do
      it 'posts feedback buttons to channel' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
        expected_payload = { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "version" => "1.2", "msteams" => { "width" => "Full" }, "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "body" => [{ "type" => "Container", "spacing" => "ExtraLarge", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "👍", "data" => { "trace_id" => nil, "query_text" => "adobe indesign", "conversation_id" => nil, "channel_unique_id" => nil, "channel_type" => nil, "scope" => "GROUP", "data" => nil, "context" => nil, "is_helpful" => true, "action_id" => "FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES" } }, { "type" => "Action.Submit", "title" => "👎", "data" => { "trace_id" => nil, "query_text" => "adobe indesign", "conversation_id" => nil, "channel_unique_id" => nil, "channel_type" => nil, "scope" => "GROUP", "data" => nil, "context" => nil, "is_helpful" => false, "action_id" => "FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO" } }, { "type" => "Action.Submit", "title" => "🎟", "data" => { "msteams" => { "type" => "task/fetch" }, "trace_id" => nil, "description" => "adobe indesign", "conversation_id" => nil, "channel_unique_id" => nil, "action_id" => "FS_SERVICE_BOT_MSTEAMS_CREATE_ADMISSIONS_TICKET" } }] }], "separator" => true, "minHeight" => "1px", "verticalContentAlignment" => "Bottom" }] } } }, realm: "ms_teams", realm_thread_id: nil, group_id: "1234", act_as: "bot" }
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
        unknown_intent = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: 'FOLLOWUP_FOR_INTENT_DETECTION', scope: 'GROUP'), scope: 'GROUP')
        unknown_intent.call
        expect(unknown_intent.send(:feedback_buttons_payload)).to eq(expected_payload)
      end
    end

    context 'when status is not FOLLOWUP_FOR_INTENT_DETECTION' do
      it 'does not post feedback buttons to channel' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(true)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: 'ERROR'), scope: 'GROUP').call
      end
    end
  end

  context 'when virtual_agent_v3 is not enabled' do
    context 'when status is FOLLOWUP_FOR_INTENT_DETECTION' do
      it 'does not post feedback buttons to channel' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:virtual_agent_v3?).and_return(false)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: 'FOLLOWUP_FOR_INTENT_DETECTION'), scope: 'GROUP').call
      end
    end
  end
  context 'when status is policy violation' do
    it 'calls the policy violation message' do
      @agent.make_current
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::PolicyViolation).to receive(:policy_violation_message).and_return("")
      response = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Group::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: 'RESPONSIBLE_AI_POLICY_VIOLATION'), scope: 'DM')
      response.call
    end
  end
end
