# frozen_string_literal: true
require 'spec_helper'
require_relative 'ask_feedback_helper'
RSpec.describe ServiceBot::Slack::AskFeedback do
  include AskFeedbackHelper

  it 'does no action when it is not valid trace' do
    allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
    allow_any_instance_of(ServiceBot::Freddy::Trace).to receive(:valid?).and_return(false)
    expect(ServiceBot::Slack::AskFeedback.new(params: create_ticket_payload).call).to be_nil
  end

  it 'returns ask feedback template for valid template' do
    @agent.make_current
    allow_any_instance_of(ServiceBot::Freddy::Trace).to receive(:valid?).and_return(true)
    allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
    expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once

    ask_feedback = ServiceBot::Slack::AskFeedback.new(params: create_ticket_payload)
    expect(ask_feedback.send(:ask_feedback_payload).with_indifferent_access).to eq(output_payload)
    ask_feedback.call
  end
end
