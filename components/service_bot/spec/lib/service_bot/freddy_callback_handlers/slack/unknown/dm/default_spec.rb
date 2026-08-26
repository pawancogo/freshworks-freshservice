# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../dm_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default do
  include DmParamsHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
  end

  before do
    allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
  end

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
                type: "mrkdwn",
                text: "Sorry, I couldn't find anything. I'll let a human help you on this one."
              }
            },
            {
              type: "actions",
              elements: [
                raise_a_ticket
              ]
            }
          ]
        }
      },
      realm: "slack",
      realm_thread_id: nil,
      realm_workspace_id: 'ABCD1234',
      reference_id: nil,
      user_email: @agent.email
    }.with_indifferent_access
  end

  def attachment_found_response
    { is_markdown: false, body: { "SLACK" => { "text" => "I am not equipped to process attachments yet. Could you please describe the details so I can assist you better.", "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "I am not equipped to process attachments yet. Could you please describe the details so I can assist you better." } }] } }, realm: "slack", user_email: "sample@freshservice.com", realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil }
  end

  def policy_violation_response
    { is_markdown: false, body: { "SLACK" => { "text" => I18n.t('answer_bot.templates.policy_violation'), "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => I18n.t('answer_bot.templates.policy_violation') } }] } }, realm: "slack", user_email: "sample@freshservice.com", realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil }
  end

  context 'when va_summarize is disabled' do
    context 'when intent type is unknown' do
      it 'calls default handler' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default.new(params: dm_params({ intent_type: 'unknown', nlu_intent: 'unknown' }))
        response_not_found.call
        expect(response_not_found.send(:default_unknown_card_payload).with_indifferent_access).to eq(output_payload)
      end
    end

    context 'when intent type is gibberish' do
      it 'calls default handler' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default.new(params: dm_params({ intent_type: 'gibberish' }))
        response_not_found.call
        expect(response_not_found.send(:default_unknown_card_payload).with_indifferent_access).to eq(output_payload)
      end
    end

    context 'when intent type is error' do
      it 'calls default handler' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default.new(params: dm_params({ intent_type: 'error' }))
        response_not_found.call
        expect(response_not_found.send(:default_unknown_card_payload).with_indifferent_access).to eq(output_payload)
      end
    end
  end

  context 'when va_summarize is enabled' do
    context 'when status is FOLLOWUP_FOR_INTENT_DETECTION' do
      it 'does not show raise a ticket button' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default.new(params: dm_params({ intent_type: 'unknown', nlu_intent: 'unknown', status: 'FOLLOWUP_FOR_INTENT_DETECTION' }))
        response_not_found.call
        expect(response_not_found.send(:default_unknown_card_payload)).to eq(follow_up_response)
      end
    end

    context 'when status is not FOLLOWUP_FOR_INTENT_DETECTION' do
      it 'does show raise a ticket response' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default.new(params: dm_params({ intent_type: 'unknown', nlu_intent: 'unknown', status: 'FOLLOWUP_INTENT_MAX_TURNS_EXCEEDED' }))
        allow(response_not_found).to receive(:conv_summary_from_freddy).and_call_original
        response_not_found.call
        expect(response_not_found).to have_received(:conv_summary_from_freddy).once
        expect(ServiceBot::Freddy::ConvSummary).to have_received(:new).with(params: dm_params({ intent_type: 'unknown', nlu_intent: 'unknown', status: 'FOLLOWUP_INTENT_MAX_TURNS_EXCEEDED' })).once
        expect(response_not_found.send(:default_unknown_card_payload)[:body]['SLACK']['text']).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
      end
    end

    context 'when status is ATTACHMENT_SIZE_EXCEEDED' do
      it 'shows the respective error message' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default.new(params: dm_params({ intent_type: 'unknown', nlu_intent: 'unknown', status: 'ATTACHMENT_SIZE_EXCEEDED' }))
        response_not_found.call
        message = response_not_found.send(:message)
        expect(message).to eq(I18n.t('answer_bot.templates.attachment_size_exceeded'))
      end
    end

    context 'when status is not present in payload' do
      it 'follow up check returns false' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default.new(params: { responses: [{ intent_type: 'error' }] })
        expect(response_not_found.send(:follow_up_required?)).to eq(false)
      end
    end

    context 'when message and hide_feedback_buttons are passed in the params' do
      it 'does not post raise button in DM' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        response_not_found = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default.new(params: dm_params(intent_type: 'error').merge({ hide_feedback_buttons: true, message: 'test message' }))
        expect(response_not_found.send(:message)).to be('test message')
        expect(response_not_found.send(:feedback_controls)[:hide_raise_a_ticket]).to be true
        response_not_found.call
      end
    end

    context 'when status is ATTACHMENT_NOT_SUPPORTED' do
      it 'does not show raise a ticket button and posts attachment found error message' do
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: attachment_found_response).and_return(double('PostMessage', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default.new(params: dm_params({ intent_type: 'unknown', nlu_intent: 'unknown', status: 'ATTACHMENT_NOT_SUPPORTED' })).call
      end
    end

    context 'when status is FOLLOWUP_FOR_INTENT_DETECTION' do
      it 'posts feedback buttons' do
        stub_freshchannel_api_call
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))

        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
          double('MessagePayloadFactory', dm_payload: feedback_with_button)
          )

        response_not_found = described_class.new(params: dm_params({intent_type: 'unknown', status: 'FOLLOWUP_FOR_INTENT_DETECTION'}))
        expect(response_not_found.send(:feedback_buttons_payload)).to eq(feedback_with_button)
      end
    end

    context 'when status is policy violation' do
      it 'calls the policy violation message' do
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: policy_violation_response).and_return(double('PostMessage', call: 'success'))
        response = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default.new(params: dm_params({ intent_type: 'unknown', nlu_intent: 'unknown', status: 'RESPONSIBLE_AI_POLICY_VIOLATION' }))
        response.call
      end
    end
    context 'when testing agent handover and live handover message cases' do
      it 'returns raise_ticket_or_live_agent message when agent live handover is enabled' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow(Account.current).to receive(:mee_agent_live_handover?).and_return(true)
        handler = described_class.new(params: dm_params({ intent_type: 'unknown', nlu_intent: 'unknown' }))
        expect(I18n).to receive(:t).with('answer_bot.templates.raise_ticket_or_live_agent')
        handler.send(:message)
      end

      it 'returns raise_a_ticket_message when agent live handover is disabled' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow(Account.current).to receive(:mee_agent_live_handover?).and_return(false)
        handler = described_class.new(params: dm_params({ intent_type: 'unknown', nlu_intent: 'unknown' }))
        expect(I18n).to receive(:t).with('answer_bot.templates.raise_a_ticket_message')
        handler.send(:message)
      end
    end
  end
  def stub_freshchannel_api_call
    allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
  end

  describe '#post_policy_violation_message' do
    it 'calls post_or_update_message if mee_slack_streaming is enabled' do
      @agent.make_current
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default).to receive(:post_or_update_message).and_return('streaming success')
      response = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default.new(params: dm_params({ intent_type: 'unknown', nlu_intent: 'unknown', status: 'RESPONSIBLE_AI_POLICY_VIOLATION' }))
      expect(response.send(:post_policy_violation_message)).to eq('streaming success')
    end
  end

  describe '#post_default_unknown_card' do
    it 'calls post_or_update_message if mee_slack_streaming is enabled' do
      @agent.make_current
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default).to receive(:post_or_update_message).and_return('streaming success')
      response = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default.new(params: dm_params({ intent_type: 'unknown', nlu_intent: 'unknown' }))
      expect(response.send(:post_default_unknown_card)).to eq('streaming success')
    end
  end
end
