# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/ocs/teams_helper'

RSpec.describe Ocs::MsTeams::DmScope::NotifyUsers, type: :serviceobject do
  include TicketHelper
  include Ocs::TeamsHelper
  include GroupHelper

  before_all do
    @account.features.oncall_scheduling.create
  end

  describe 'call' do
    let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
    let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }
    let(:create_params_teams) { ticket_created_params_teams }
    let(:update_params_teams) { ticket_updated_params_teams(action_id: 'acknowledge', oncall_ticket: ocs_ticket).merge({ template: 'ticket_updated_notification_msteams' }) }

    it 'should post ticket created message successfully to specified users for teams' do
      expect_any_instance_of(Ocs::MsTeams::DmScope::NotifyUsers).to receive(:ticket_created_call).at_least(:once).and_return(true)
      obj = described_class.new(create_params_teams)
      expect(obj.send(:user_ids)).to match_array(create_params_teams[:notify_to].collect { |i| i[:user_id] })
      expect(obj.call).to be_truthy
    end

    it 'should post ticket updated message successfully to specified users for teams' do
      expect_any_instance_of(Ocs::MsTeams::DmScope::Message::TicketUpdated).to receive(:call).at_least(:once).and_return(true)
      obj = described_class.new(update_params_teams)
      User.current = add_test_agent(@account)
      expect(obj.call).to be_truthy
    end
  end
end
