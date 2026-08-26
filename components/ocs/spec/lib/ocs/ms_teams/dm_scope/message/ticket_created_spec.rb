# frozen_string_literal: true

require_relative '../../../../../spec_helper'
require_relative '../../../../../helpers/ocs/teams_helper'

RSpec.describe Ocs::MsTeams::DmScope::Message::TicketCreated, type: :serviceobject do
  include TicketHelper
  include Ocs::TeamsHelper

  before { @agent.make_current }
  before_all do
    @oncall_ticket = create_ticket({ status: 2, subject: 'Sample "ocs" ticket' })
    @callback_meta = { notification_log_id: SecureRandom.hex }
    @params_teams = notify_created_ticket_params_teams
    @obj_teams = described_class.new(**@params_teams)
  end

  describe 'call_channel' do
    it 'should post ticket created message successfully for a specified user to ms_teams' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_return(true)
      expect(@obj_teams.send(:notify_params).keys).to match_array(ticket_created_keys_teams)
      message_payload = @obj_teams.send(:message)
      expect(message_payload).to eq(expected_message(@params_teams[:payload][:channel_type], @params_teams[:payload][:template], @params_teams[:payload][:shift_name]))
      expect(message_payload.keys).to match_array(message_payload_factory_keys)
      expect(@obj_teams.call).to be_truthy
    end
  end

  private

  def expected_message(channel_type, template, shift_name)
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: { user_email: @agent.email, channel_type: channel_type },
      template: template,
      template_params: construct_notify_params(shift_name, channel_type)
    ).dm_payload
  end

  def construct_notify_params(shift_name, channel_type)
    Ocs::MsTeams::DmScope::TemplateParamsBuilder.new(
      ticket_display_id: @oncall_ticket.display_id,
      user_email: @agent.email,
      ocs_user_scope: 'agent',
      callback_meta: @callback_meta,
      shift_name: shift_name,
      channel_type: channel_type
    ).ticket_created_params
  end
end
