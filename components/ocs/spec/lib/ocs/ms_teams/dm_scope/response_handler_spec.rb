# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/ocs/teams_helper'

RSpec.describe Ocs::MsTeams::DmScope::ResponseHandler, type: :serviceobject do
  include TicketHelper
  include Ocs::TeamsHelper
  include GroupHelper

  let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
  let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }

  before(:each) do
    @account.features.oncall_scheduling.create
  end

  describe '#valid_ocs_ticket?' do
    context 'OCS actions for non-ocs ticket' do
      shared_examples 'non_ocs_ticket' do |action|
        context "when trying to #{action} non_ocs_ticket" do
          it "should throw error saying #{action} not allowed for non ocs ticket for teams" do
            params = ticket_updated_params_teams(action_id: action, oncall_ticket: ocs_ticket)
            ocs_action_on_non_ocs_ticket(params)
          end
        end
      end

      include_examples 'non_ocs_ticket', 'acknowledge'
      include_examples 'non_ocs_ticket', 'resolve'
      include_examples 'non_ocs_ticket', 'escalate'
    end

    context 'OCS actions for already resolved/closed ticket' do
      shared_examples 'already_resolved' do |action|
        context "when trying to #{action} already_resolved" do
          it "should throw error saying #{action} not allowed for already resolved ticket for teams" do
            params = ticket_updated_params_teams(action_id: action, oncall_ticket: ocs_ticket)
            ocs_action_on_resolved_closed_ticket(params, action)
          end
        end
      end

      include_examples 'already_resolved', 'acknowledge'
      include_examples 'already_resolved', 'escalate'

      context 'OCS action - resolve for already_resolved ticket' do
        it 'should update_teams_hook_and_send_notification for teams' do
          expect_any_instance_of(Ocs::MsTeams::DmScope::ResponseHandler).to receive(:update_channel_hook_and_send_notification).at_least(:once).and_return(true)
          params = ticket_updated_params_teams(action_id: 'resolve', oncall_ticket: ocs_ticket)
          obj = described_class.new(params)
          ocs_ticket.skip_closure_rules = true
          ocs_ticket.update(status: ::Ticket::ApiTicketConstants::RESOLVED)
          expect(obj.call).to be_truthy
          expect(obj.send(:update_channel_hook_and_send_notification)).to be_truthy
        end
      end
    end

    context 'OCS actions for deleted ticket' do
      shared_examples 'deleted_ticket' do |action|
        context "when trying to #{action} deleted_ticket" do
          it "should throw error saying #{action} not allowed for deleted_ticket for teams" do
            params = ticket_updated_params_teams(action_id: action, oncall_ticket: ocs_ticket)
            ocs_action_on_deleted_ticket(params, action)
          end
        end
      end

      include_examples 'deleted_ticket', 'acknowledge'
      include_examples 'deleted_ticket', 'resolve'
      include_examples 'deleted_ticket', 'escalate'
    end

    # ideally should not allow OCS actions for spam ticket
    # this is a bug to be fixed across channels, currently same behaviour preserved as that of other channels (email)
    context 'OCS actions for spam ticket' do
      shared_examples 'spam_ticket' do |action|
        context "when trying to #{action} spam_ticket" do
          it 'should update_teams_hook_and_send_notification' do
            params = ticket_updated_params_teams(action_id: action, oncall_ticket: ocs_ticket)
            expect_any_instance_of(Ocs::MsTeams::DmScope::ResponseHandler).to receive(:update_channel_hook_and_send_notification).at_least(:once).and_return(true)
            ocs_action_on_spam_ticket(action, params)
          end
        end
      end

      include_examples 'spam_ticket', 'acknowledge'
      include_examples 'spam_ticket', 'resolve'
      include_examples 'spam_ticket', 'escalate'
    end
  end

  describe '#acknowledge request' do
    let(:params_teams) { ticket_updated_params_teams(action_id: 'acknowledge', oncall_ticket: ocs_ticket) }
    let(:obj_teams) { described_class.new(params_teams) }

    before(:each) do
      expect_any_instance_of(Account).to receive(:installed_app_data).at_least(:once).and_return(service_bot_stub)
    end

    context 'when ticket is already acknowledged' do
      it 'should update_teams_hook and send notification' do
        expect_any_instance_of(Ocs::MsTeams::DmScope::ResponseHandler).to receive(:update_channel_hook).at_least(:once).and_return(true)
        ocs_ticket.acknowledged_by = @agent
        ocs_ticket.save
        expect(ocs_ticket.acknowledged_by_id).to be(@agent.id)
        expect(obj_teams.call).to be_truthy
        expect(obj_teams.send(:update_channel_hook)).to be_truthy
        expect(obj_teams.send(:notify_others)).to be_truthy
      end
    end

    context 'when ticket is not acknowledged and' do
      it 'should acknowledge and update_channel_hook_and_send_notification for teams' do
        expect_any_instance_of(Ocs::MsTeams::DmScope::ResponseHandler).to receive(:update_channel_hook_and_send_notification).at_least(:once).and_return(true)
        expect(ocs_ticket.acknowledged_by).to be(nil) # not acknowledged before call
        expect(obj_teams.call).to be_truthy
        expect(ocs_ticket.reload.acknowledged_by).to eq(@agent) # acknowledged after call
        expect(obj_teams.send(:update_channel_hook_and_send_notification)).to be_truthy
      end
    end
  end

  describe '#resolve request' do
    let(:params_teams) { ticket_updated_params_teams(action_id: 'resolve', oncall_ticket: ocs_ticket) }
    let(:obj_teams) { described_class.new(params_teams) }

    before(:each) do
      expect_any_instance_of(Account).to receive(:installed_app_data).at_least(:once).and_return(service_bot_stub)
    end

    context 'when ticket is not resolved' do
      context 'when ticket status update succeeds' do
        it 'should update_teams_hook_and_send_notification for teams' do
          expect_any_instance_of(Ocs::MsTeams::DmScope::ResponseHandler).to receive(:update_channel_hook_and_send_notification).at_least(:once).and_return(true)
          expect(ocs_ticket.active?).eql?(true) # not resolved before call
          expect(obj_teams.call).to be_truthy
          expect(ocs_ticket.active?).eql?(false) # resolved after call
          expect(obj_teams.send(:update_channel_hook_and_send_notification)).to be_truthy
        end
      end

      context 'when ticket status update fails' do
        it 'should update_teams_hook_with_error_details_and_send_notification for teams' do
          expect_any_instance_of(Ocs::MsTeams::DmScope::ResponseHandler).to receive(:update_channel_with_error_details).at_least(:once).and_return(true)
          expect(ocs_ticket.active?).eql?(true) # not resolved before call
          expect(obj_teams.call).to be_truthy
          expect(ocs_ticket.active?).eql?(false) # resolved after call
          expect(obj_teams.send(:update_channel_with_error_details)).to be_truthy
        end
      end
    end
  end

  describe '#escalate request' do
    let(:params_teams) { ticket_updated_params_teams(action_id: 'escalate', oncall_ticket: ocs_ticket) }
    let(:obj_teams) { described_class.new(params_teams) }

    before(:each) do
      expect_any_instance_of(Account).to receive(:installed_app_data).at_least(:once).and_return(service_bot_stub)
      expect_any_instance_of(Ocs::MsTeams::DmScope::ResponseHandler).to receive(:update_channel_hook).at_least(:once).and_return(true)
    end

    it 'should update_teams_hook_and_send_notification only for teams' do
      expect(obj_teams.call).to be_truthy
      expect(obj_teams.send(:update_channel_hook)).to be_truthy
      expect(obj_teams.send(:notify_others)).to be_truthy
    end
  end
end
