# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/ocs/teams_helper'

RSpec.describe Ocs::MsTeams::DmScope::TemplateParamsBuilder, type: :serviceobject do
  include TicketHelper
  include Ocs::TeamsHelper
  include GroupHelper

  let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
  let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }
  let(:input_teams) do {
    channel_type: :ms_teams,
    ticket_display_id: ocs_ticket.display_id,
    user_email: @agent.make_current.email,
    ocs_user_scope: :agent,
    callback_meta: { notification_log_id: SecureRandom.hex }
  }
  end

  before do
    @account.features.oncall_scheduling.create
    expect_any_instance_of(Account).to receive(:installed_app_data).at_least(:once).and_return(service_bot_stub)
  end

  describe 'ticket_created_params_teams' do
    let(:obj) { described_class.new(input_teams) }
    let(:output) { obj.ticket_created_params }

    it 'should construct ticket params successfully for ticket created event' do
      expect(output.keys).to match_array(ticket_created_keys_teams)
    end

    context 'when ocs_ticket is not acknowledged and not resolved' do
      it 'should construct all 3 ocs action buttons(acknowledge, resolve, escalate)' do
        expect(output.dig(:ocs_agent_actions, :buttons)).to match_array([:acknowledge, :resolve, :escalate])
      end
    end

    context 'when ocs_ticket is acknowledged but not resolved' do
      it 'should construct all 3 ocs action buttons(resolve, escalate)' do
        ocs_ticket.acknowledged_by = @agent
        ocs_ticket.save
        expect(output.dig(:ocs_agent_actions, :buttons)).to match_array([:acknowledge, :resolve, :escalate])
      end
    end

    context 'when ocs_ticket is acknowledged and resolved' do
      it 'should not construct any ocs action buttons' do
        ocs_ticket.acknowledged_by = @agent
        ocs_ticket.save
        ocs_ticket.skip_closure_rules = true
        ocs_ticket.update(status: ::Ticket::ApiTicketConstants::RESOLVED)
        expect(output.dig(:ocs_agent_actions, :buttons)).to match_array([])
      end
    end

    context 'when ocs_user_scope is stakeholder' do
      it 'should not construct any ocs action buttons' do
        input_teams[:ocs_user_scope] = 'stakeholder'
        expect(output[:ocs_agent_actions]).to eq(nil)
      end
    end

    context 'when ocs_user_scope is agent' do
      it 'should construct all 3 ocs action buttons(acknowledge, resolve, escalate)' do
        expect(output.dig(:ocs_agent_actions, :buttons)).to match_array([:acknowledge, :resolve, :escalate])
      end
    end
  end

  describe 'ticket_updated_params_teams' do
    let(:obj) { described_class.new(input_teams) }

    it 'should construct ticket params successfully for ticket updated event' do
      output = obj.ticket_updated_params
      expect(output.keys).to match_array(ticket_updated_keys_teams_notify_params)
    end

    shared_examples 'ocs_agent_actions_on_ticket_update' do |action_id|
      context "when #{action_id} button is clicked" do
        it 'should not give return any ocs_agent_actions' do
          input_teams[:action_id] = action_id
          allow(obj).to receive(:resolve_case?).and_return(true) if action_id == 'resolve'
          output = obj.ticket_updated_params
          expect(output[:ocs_agent_actions]).to eql([])
        end
      end
    end

    include_examples 'ocs_agent_actions_on_ticket_update', 'acknowledge'
    include_examples 'ocs_agent_actions_on_ticket_update', 'resolve'
    include_examples 'ocs_agent_actions_on_ticket_update', 'escalate'
  end
end
