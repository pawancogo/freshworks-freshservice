# frozen_string_literal: true
module Freddy
  class SimilarTickets
    def initialize(ml_response: nil, item: nil)
      @ml_response = ml_response
      @item = item
    end

    def fetch_suggestions
      unresolved_status = Helpdesk::TicketStatus.unresolved_statuses(Account.current)
      unresolved_tkt_ids = process_suggested_ticket_ids(@ml_response['unresolved_similar_tickets'], unresolved_status)
      resolved_status = Ticket::TicketField::TicketStatus::RESOLVED_STATUSES
      resolved_tkt_ids = process_suggested_ticket_ids(@ml_response['resolved_similar_tickets'], resolved_status)
      { 'similar_ticket_suggestions': { 'resolved': resolved_tkt_ids - downvoted_ids, 'unresolved': unresolved_tkt_ids - downvoted_ids }}
    end

    def self.get_permissible_tickets(ticket_ids, id_column, parent_ticket, include_associations = [], status_cond = [])
      tickets_by_id_column = Account.current.tickets.where(where_cond(ticket_ids, id_column, parent_ticket, status_cond)).visible.permissible(User.current).includes(include_associations).group_by(&id_column)
      ordered_ids = (ticket_ids.map(&:to_i)) & tickets_by_id_column.keys
      ordered_ids.map { |id| tickets_by_id_column[id].first }
    end

    private

    def downvoted_ids
      @_downvoted_ids ||= ::UserFeedback::Feedback.where(sentiment:'negative', parent_context_id:@item.display_id, account_id: Account.current.id).pluck(:context_id) || []
    end

    def process_suggested_ticket_ids(ticket_hsh, status_cond)
      ticket_ids = ticket_hsh.sort_by { |hsh| hsh['score'] }.reverse.map { |hsh| hsh['ticket_id'].to_i }
      ticket_ids.delete(@item.id)
      ticket_ids.blank? ? [] : self.class.get_permissible_tickets(ticket_ids, :id, @item, [], status_cond).map(&:display_id).take(30)
    end

    def self.where_cond(ticket_ids, id_column, parent_ticket, status_cond)
      where_condition = { id_column => ticket_ids, :ticket_type => parent_ticket.ticket_type, :workspace_id => parent_ticket.workspace_id }
      where_condition[:status] = status_cond if status_cond.present?
      where_condition
    end
  end
end
