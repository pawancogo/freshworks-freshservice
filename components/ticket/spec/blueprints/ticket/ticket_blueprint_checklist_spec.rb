# frozen_string_literal: true
require_relative '../../spec_helper'

describe ::Ticket::TicketBlueprint, 'checklist features', type: :blueprint do
  include TicketHelper
  include Itil::ItilModuleHelper

  before do
    @account.reload
    @test_ticket = create_ticket(status: 3, requester_id: @agent.id)
    @itil_ticket = @test_ticket.build_itil_ticket(requested_for: @test_ticket.requester_id)
    @itil_ticket.save!
  end

  describe 'requested_for_id in associated_skeleton view' do
    context 'when esm_agent_checklist feature is enabled' do
      before do
        allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
      end

      it 'includes requested_for_id in the response' do
        json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :associated_skeleton)
        expect(json.keys).to include('requested_for_id')
      end

      it 'returns the correct requested_for_id value' do
        json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :associated_skeleton)
        expect(json['requested_for_id']).to eq(@test_ticket.requested_for_id)
      end
    end

    context 'when esm_agent_checklist feature is disabled' do
      before do
        allow(Account.current).to receive(:esm_agent_checklist?).and_return(false)
      end

      it 'does not include requested_for_id in the response' do
        json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :associated_skeleton)
        expect(json.keys).not_to include('requested_for_id')
      end
    end
  end
end
