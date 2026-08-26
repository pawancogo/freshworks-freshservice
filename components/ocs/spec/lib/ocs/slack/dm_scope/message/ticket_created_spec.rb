# frozen_string_literal: true

require_relative '../../../../../spec_helper'
require_relative '../../../../../helpers/ocs/slack_helper'

RSpec.describe Ocs::Slack::DmScope::Message::TicketCreated, type: :serviceobject do
  include TicketHelper
  include Ocs::SlackHelper

  before { @agent.make_current }
  before_all do
    @oncall_ticket = create_ticket({ status: 2, subject: 'Sample "ocs" ticket' })
    @callback_meta = { notification_log_id: SecureRandom.hex }
    @params_slack = notify_created_ticket_params_slack
    @obj_slack = described_class.new(**@params_slack)
  end

  describe 'call_channel' do
    it 'should post ticket created message successfully for a specified user to slack' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_return(true)
      expect(@obj_slack.send(:notify_params).keys).to match_array(ticket_created_keys)
      message_payload = @obj_slack.send(:message)
      expect(message_payload).to eq(expected_message(@params_slack[:payload][:channel_type], @params_slack[:payload][:template]))
      expect(message_payload.keys).to match_array(message_payload_factory_keys)
      expect(@obj_slack.call).to be_truthy
    end
  end

  private

  def expected_message(channel_type, template)
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: { user_email: @agent.email, channel_type: channel_type },
      template: template,
      template_params: construct_notify_params(channel_type)
    ).dm_payload
  end

  def construct_notify_params(channel_type)
    Ocs::Slack::DmScope::TemplateParamsBuilder.new(
      ticket_display_id: @oncall_ticket.display_id,
      user_email: @agent.email,
      ocs_user_scope: 'agent',
      callback_meta: @callback_meta,
      channel_type: channel_type
    ).ticket_created_params
  end
end
