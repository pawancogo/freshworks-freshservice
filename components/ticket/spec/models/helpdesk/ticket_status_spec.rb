# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Helpdesk::TicketStatus, type: :model do
  include TicketHelper
  include GroupHelper
  include SlaHelper

  let_it_be(:account) { @account }
  let_it_be(:group) { create_group(account) }
  let_it_be(:ticket_status) { Helpdesk::TicketStatus.find_by(status_id: 3) }
  let_it_be(:ticket) { create_ticket({status: ticket_status.status_id}, group) }

  before_all do
    account.make_current
  end

  before do
    ticket.reload
    ticket_status.reload
    ticket.ticket_states.update(sla_timer_stopped_at: nil)
  end

  describe '#update_tickets_sla' do
    it 'calls trigger_central_changes_v2 on each ticket' do
      expect_any_instance_of(Helpdesk::Ticket).to receive(:trigger_central_changes_v2)

      ticket_status.update_tickets_sla
    end
  end

  describe '#update_tickets_dueby' do
    before do
      ticket_status.update(stop_sla_timer: false)
    end

    it 'tracks due_by changes and calls trigger_central_changes_v2' do
      ticket.update(due_by: 2.hours.from_now)
      ticket.ticket_states.update(sla_timer_stopped_at: 1.hour.ago)
      old_due_by = ticket.due_by
      new_due_by = 3.hours.from_now

      allow_any_instance_of(Helpdesk::Ticket).to receive(:update_dueby) do |tkt|
        tkt.instance_variable_set(:@due_by, new_due_by)
        allow(tkt).to receive(:due_by).and_return(new_due_by)
      end

      expect_any_instance_of(Helpdesk::Ticket).to receive(:trigger_central_changes_v2) do |_tkt, changes|
        expect(changes[:due_by]).to be_an(Array)
        expect(changes[:due_by]).to eq([old_due_by, new_due_by])
      end

      ticket_status.update_tickets_dueby
    end

    it 'passes empty hash when no due_by changes are needed' do
      # Set up scenario where due_by <= sla_timer_stopped_at (no update needed)
      due_by = 1.hour.from_now
      sla_timer_stopped_at = 2.hours.from_now

      ticket.update(due_by: due_by)
      ticket.ticket_states.update(sla_timer_stopped_at: sla_timer_stopped_at)

      expect_any_instance_of(Helpdesk::Ticket).to receive(:trigger_central_changes_v2).with({})

      ticket_status.update_tickets_dueby
    end
  end
end
