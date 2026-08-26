# frozen_string_literal: true

require_relative '../../../../../spec_helper'
require_relative '../../../../../helpers/ocs/teams_helper'

RSpec.describe Ocs::MsTeams::DmScope::Message::TicketUpdated, type: :serviceobject do
  include TicketHelper
  include Ocs::TeamsHelper

  let(:notify_to) { add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id}) }
  let(:params_teams) do {
    payload: {
      ticket_display_id: oncall_ticket.display_id,
      user_email: notify_to.email,
      action_id: :acknowledge,
      performer_id: @agent.id,
      channel_type: 'ms_teams',
      template: 'ticket_updated_notification_msteams'
    }
  }
  end
  let(:obj_teams) { described_class.new(**params_teams) }

  describe 'call' do
    it 'should post ticket updated message successfully for a specified user to teams' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_return(true)
      expect(obj_teams.send(:notify_params).keys).to match_array(ticket_updated_keys_teams_notify_params)
      expect(obj_teams.send(:message).keys).to match_array(message_payload_factory_keys)
      expect(obj_teams.call).to be_truthy
    end
  end
end
