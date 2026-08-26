# frozen_string_literal: true

require 'spec_helper'
require_relative '../../unknown_intent_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::Default do
  include UnknownIntentParamsHelpers

  context 'when va_summarize is disabled' do
    context 'when intent type is unknown' do
      it 'nlu intent is unknown' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        @agent.make_current
        stub_channel_id
        Account.current.main_portal_from_cache.make_current
        response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown'), scope: 'DM')
        payload = response_not_found.send(:default_unknown_card_payload)
        expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
        response_not_found.call

        unknown_intent_values = payload.dig(:override, :MS_TEAMS, :values)
        expect(unknown_intent_values.keys).to eq(%i(account_domain show_button feedback_meta raise_a_ticket message))
        expect(unknown_intent_values.dig(:feedback_meta).keys).to eq(%i(account_id trace_id is_helpful query_text keyword_query search_on_portal_url scope conversation_id raise_ticket place_request_action_id account_domain event_type))
      end
    end
  end

  context 'when va_summarize is enabled' do
    context 'when status is FOLLOWUP_FOR_INTENT_DETECTION' do
      it 'does not show raise a ticket button' do
        @agent.make_current
        stub_channel_id
        enable_chatgpt
        response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: 'FOLLOWUP_FOR_INTENT_DETECTION'), scope: 'DM')
        response_not_found.call
        message = response_not_found.send(:message)
        expect(message).to eq('Hi')
      end
    end

    context 'when status is ATTACHMENT_NOT_SUPPORTED' do
      it 'shows the respective error message' do
        @agent.make_current
        stub_channel_id
        enable_chatgpt
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
        response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: 'ATTACHMENT_NOT_SUPPORTED'), scope: 'DM')
        response_not_found.call
        message = response_not_found.send(:message)
        expect(message).to eq(I18n.t('answer_bot.templates.attachment_found_error_message'))
      end
    end

    context 'when status is ATTACHMENT_SIZE_EXCEEDED' do
      it 'shows the respective error message' do
        @agent.make_current
        stub_channel_id
        enable_chatgpt
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
        response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: 'ATTACHMENT_SIZE_EXCEEDED'), scope: 'DM')
        response_not_found.call
        message = response_not_found.send(:message)
        expect(message).to eq(I18n.t('answer_bot.templates.attachment_size_exceeded'))
      end
    end

    context 'when status is not FOLLOWUP_FOR_INTENT_DETECTION' do
      it 'does show raise a ticket response' do
        @agent.make_current
        stub_channel_id
        enable_chatgpt
        allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
        response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: 'FOLLOWUP_INTENT_MAX_TURNS_EXCEEDED'), scope: 'DM')
        allow(response_not_found).to receive(:conv_summary_from_freddy).and_call_original
        response_not_found.call
        message = response_not_found.send(:message)
        expect(response_not_found).to have_received(:conv_summary_from_freddy).once
        expect(ServiceBot::Freddy::ConvSummary).to have_received(:new).with(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: 'FOLLOWUP_INTENT_MAX_TURNS_EXCEEDED')).once
        expect(message).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
      end
    end

    context 'when status is not present in payload' do
      it 'follow up check returns false' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::Default.new(params: { responses: [{ intent_type: 'error' }] }, scope: 'DM')
        expect(response_not_found.send(:follow_up_required?)).to eq(false)
      end
    end
  end
  context 'when status is policy violation' do
    it 'calls the policy violation message' do
      @agent.make_current
      stub_channel_id
      enable_chatgpt
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::PolicyViolation).to receive(:policy_violation_message).and_return("")
      response = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::Default.new(params: payload(intent: 'unknown', nlu_intent: 'unknown', status: 'RESPONSIBLE_AI_POLICY_VIOLATION'), scope: 'DM')
      response.call
    end
  end
end
