# frozen_string_literal: true
module Helpdesk::TicketResponderHelper
  def create_responder_groups(ticket, group, account)
    ticket_responders = FactoryBot.build(:ticket_responders,
                                      object_id: group.id,
                                      account_id: account.id, ticket_id: ticket.id)
    ticket_responders.save!
    ticket_responders
  end

  def destroy_responder_groups(ticket)
    ticket.ticket_responders.delete_all
  end
end
