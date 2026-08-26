# frozen_string_literal: false
require 'spec_helper'
require_relative './expected_payload_helper.rb'
RSpec.describe ServiceBot::Slack::Notifications::Dm::WelcomeMessage do
  include ServiceBot::Slack::Notifications::Dm::ExpectedPayloadHelper

  before do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return({})
  end

  def channel_context
    {
      user_email: "sample@freshservice.com",
      channel_type: 'SLACK'
    }
  end

  def template_params
    {
    "name": "Support"
    }
  end

  def params
    {
      "object_id": 75,
      "options": {
        "notifier_id": 1
      }
    }
  end

  describe '#call' do
    context 'when VA is integrated with slack' do
      it 'sends welcome message' do
        welcome_message_notification = ServiceBot::Slack::Notifications::Dm::WelcomeMessage.new(params: params)
        expect(welcome_message_notification.send(:welcome_message_payload)).to eq(expected_welcome_message_output({user_name: template_params[:name], email: channel_context[:user_email]}))
        welcome_message_notification.call
      end
    end
  end
end
