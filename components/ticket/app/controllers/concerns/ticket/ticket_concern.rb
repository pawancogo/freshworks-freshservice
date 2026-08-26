module Ticket::TicketConcern
  extend ActiveSupport::Concern

  def verify_ticket_permission(user = api_current_user, ticket = @item, should_throw_error = true)
    # Should not allow to update/show/restore/add(or)edit(or)delete(or)show conversations or time_entries to a ticket if ticket is deleted forever or user doesn't have permission
    if !user.has_ticket_permission?(ticket) || (!ticket.archive_ticket? && ticket.schema_less_ticket.try(:trashed))
      Rails.logger.error "Params: #{params.inspect} User: #{user.id} doesn't have permission to ticket display_id: #{ticket.display_id}"
      render_request_error :access_denied, 403 if should_throw_error
      return false
    end
    true
  end
end
