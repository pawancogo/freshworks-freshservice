# frozen_string_literal: true

require 'spec_helper'
require_relative './raise_ticket_feedback_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::RaiseTicketFeedback do
  include RaiseTicketFeedbackHelper
  def updated_payload
    {
      "channel_id": 7839866231326594000,
      "slack_response_url": "https://hooks.slack.com/actions/T03T50Y0QAY/3923261095090/B9PmlzjdFisbnIVr7XqXaJHg",
      "is_markdown": false,
      "body": {
        "replace_original": true,
        "blocks": [{ "type": "divider"} , { "type": "section", "text": { "type": "mrkdwn", "text": "Thanks for your feedback. 👍" } } ] }
    }
  end

  def sidekiq_payload
    {
      "event_timestamp": "2022-08-22T09:51:58+05:30",
      "event_source": "freshchannels::slack",
      "event_source_data": {},
      "product": "freshservice",
      "account_id": "1",
      "trace_id": "b49ef70f-dc6c-4e61-8ed3-b2bf8c631d01",
      "feedback_type": "advice",
      "event_type": "raise_ticket_reason",
      "is_helpful": false
    }.merge("event_data": {
      "shown_irrelevant_responses": true
    }.with_indifferent_access)
  end

  def feedback_params
    {
      "event_source": "freshchannels::slack",
      "trace_id": "b49ef70f-dc6c-4e61-8ed3-b2bf8c631d01",
      "query_text": null,
      "feedback": "shown_irrelevant_responses"
    }
  end

  describe '#call' do
    context 'when feedback button is selected' do
      it 'calls update_with_thanks_message_in_dm method' do
        stub_request(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/messages/slack/hooks").to_return(body: {}.to_json, status: 200)
        update_in_thread_payload = ServiceBot::Actions::HooksPayloadFactory.new(
          params: payload,
          template: :thanks_for_feedback).update_payload
        payload_keys = [:channel_id, :slack_response_url, :is_markdown, :body]
        expect(update_in_thread_payload.keys).to match_array(payload_keys)
        expect(ServiceBot::Actions::SlackHooks.new(payload: updated_payload).call).to be_truthy
        expect(ServiceBot::Actions::SlackHooks.new(payload: updated_payload).call.body).to eq('{}')
        ServiceBot::ExperienceHandler::Slack::RaiseTicketFeedback.new(params: payload).call
      end

      it 'calls send_feedback_to_freddy method' do
        Sidekiq::Testing.inline! do
          ServiceBot::ExperienceHandler::Slack::RaiseTicketFeedback.new(params: payload).call
        end
      end
    end
  end
end
