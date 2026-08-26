# frozen_string_literal: true

require_relative '../../../../../spec_helper'
require_relative '../../../../../helpers/ocs/teams_helper'

RSpec.describe Ocs::MsTeams::DmScope::Message::UpdateHook, type: :serviceobject do
  include TicketHelper
  include Ocs::TeamsHelper
  include GroupHelper

  let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
  let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }
  let(:params_teams) { ticket_updated_params_teams(action_id: 'acknowledge', oncall_ticket: ocs_ticket) }
  let(:obj_teams) { described_class.new(params_teams) }

  before do
    expect_any_instance_of(Account).to receive(:installed_app_data).at_least(:once).and_return(service_bot_stub)
  end

  let(:hooks_payload_factory_keys_teams) { [:body, :is_markdown, :realm, :user_email, :view_id] }

  describe 'call' do
    it 'should post ticket updated message successfully for a specified user to teams' do
      expect_any_instance_of(ServiceBot::Actions::TeamsHooks).to receive(:call).once.and_return(true)
      expect(obj_teams.send(:template_params).keys).to match_array(ticket_updated_keys_teams)
      expect(obj_teams.send(:update_payload).keys).to match_array(hooks_payload_factory_keys_teams)
      expect(obj_teams.call).to be_truthy
    end
  end
end
