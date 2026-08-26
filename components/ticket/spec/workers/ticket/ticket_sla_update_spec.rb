# frozen_string_literal: true
RSpec.describe Ticket::TicketSlaUpdate, type: :worker do
  describe '#perform' do

    it 'when sla updated' do
      ticket_status = Helpdesk::TicketStatus.find_by(status_id: 3)
      args = {ticket_status_id: ticket_status.id}
      described_class.new.perform(args)
    end

    it 'when deleted_changed' do
      ticket_status = Helpdesk::TicketStatus.find_by(status_id: 3)
      args = {ticket_status_id: ticket_status.id, deleted_changed: true}
      described_class.new.perform(args)
    end

    it 'when stop_sla_timer_changed' do
      ticket_status = Helpdesk::TicketStatus.find_by(status_id: 3)
      args = {ticket_status_id: ticket_status.id, stop_sla_timer_changed: true}
      described_class.new.perform(args)
    end
  end
end
