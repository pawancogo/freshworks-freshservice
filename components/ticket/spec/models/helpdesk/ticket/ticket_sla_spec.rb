# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Helpdesk::Ticket, type: :model do
  include TicketHelper
  include GroupHelper

  describe '#update_sla_values' do
    let_it_be(:group) { create_group(@account, { ticket_assign_type: 1, name: 'dummy group' }) }
    let_it_be(:ticket) { create_ticket({ isescalated: false, fr_escalated: false }, group) }

    before_all do
      @account.make_current
    end

    before do
      @account.reload
      @account.make_current
      allow(ticket).to receive(:trigger_central_changes_v2)
      allow(ticket).to receive(:manual_publish_to_rmq)
    end

    # Classification: Medium — guards persistence + observer-facing behavior without a full save.
    # Type: Happy Path — standard escalation flag update through update_sla_values.
    # Scenario: Helpdesk::Ticket#update_sla_values writes isescalated via update_all while the in-memory
    #   record still reflects ActiveRecord dirty tracking for that attribute and updated_at.
    # Impact: If dirty state were cleared or diverged from DB, downstream central/report paths that rely
    #   on in-memory changes or re-save flows could misbehave silently after SLA updates.
    it 'persists the SLA column via update_all and keeps ActiveRecord dirty tracking on the instance' do
      ticket.update_sla_values('isescalated', true)

      expect(Helpdesk::Ticket.where(id: ticket.id).pick(:isescalated)).to eq(true)

      expect(ticket.isescalated).to eq(true)
      expect(ticket).to be_changed
      expect(ticket.will_save_change_to_isescalated?).to be(true)
      expect(ticket.changes).to include('isescalated' => [false, true])
    end

    it 'keeps change tracking when updating fr_escalated' do
      ticket.update_sla_values('fr_escalated', true)

      expect(Helpdesk::Ticket.where(id: ticket.id).pick(:fr_escalated)).to eq(true)
      expect(ticket.fr_escalated).to eq(true)
      expect(ticket).to be_changed
      expect(ticket.will_save_change_to_fr_escalated?).to be(true)
      expect(ticket.changes).to include('fr_escalated' => [false, true])
    end
  end
end
