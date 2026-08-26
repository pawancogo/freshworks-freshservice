# frozen_string_literal: true

require_relative '../../../../../spec_helper'
require_relative '../../../../../helpers/ocs/slack_helper'

RSpec.describe Ocs::Slack::DmScope::Message::TicketUpdated, type: :serviceobject do
  include TicketHelper
  include Ocs::SlackHelper

  let(:notify_to) { add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id}) }
  let(:params_slack) do {
    payload: {
      ticket_display_id: oncall_ticket.display_id,
      user_email: notify_to.email,
      action_id: :acknowledge,
      performer_id: @agent.id,
      channel_type: 'slack',
      template: 'ticket_updated_notification'
    }
  }
  end
  let(:obj_slack) { described_class.new(**params_slack) }

  describe 'call' do
    it 'should post ticket updated message successfully for a specified user to slack' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).at_least(:once).and_return(true)
      expect(obj_slack.send(:notify_params).keys).to match_array(ticket_updated_keys_notify_params)
      expect(obj_slack.send(:message).keys).to match_array(message_payload_factory_keys)
      expect(obj_slack.call).to be_truthy
    end
  end
end
