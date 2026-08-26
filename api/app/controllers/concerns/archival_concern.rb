# frozen_string_literal: true
module ArchivalConcern
  extend ActiveSupport::Concern

  def load_archive_supported_actions
    # can be overridden
  end

  def archival_scoper
    return Account.current.archived_tickets.permissible(User.current) if User.current
    Rails.logger.info "Current user is not available for account:#{Account.current.id}"
    Account.current.archived_tickets
  end

  def cant_perform_action_on_archived_ticket
    !load_archive_supported_actions.nil? && !load_archive_supported_actions.include?(action)
  end

  def fetch_archived_entity(entity_display_id, load_sudo_model_object = false, load_associations = false)
    return unless Account.current.ticket_archival? && entity_display_id.present?
    archived_entry = archival_scoper.from_non_archived_workspaces.find_by(display_id: entity_display_id)
    render_request_error(:cant_perform_action_on_archived_ticket, 403) if archived_entry && cant_perform_action_on_archived_ticket
    return archived_entry unless archived_entry && load_sudo_model_object
    return Helpdesk::Archived::Ticket.get_sudo_archived_object(archived_entry) unless load_associations
    Helpdesk::Archived::Ticket.load_archived_associations(archived_entry.display_id, archived_entry)
  end

  def fetch_archived_entity_by_ticket_id(entity_id, load_sudo_model_object = false)
    return unless Account.current.ticket_archival? && entity_id.present? && (load_archive_supported_actions.nil? || load_archive_supported_actions.include?(action))
    archived_entry = archival_scoper.find_by(ticket_id: entity_id)
    (archived_entry && load_sudo_model_object) ? Helpdesk::Archived::Ticket.get_sudo_archived_object(archived_entry) : archived_entry
  end

  def fetch_archived_ticket(tkt_display_id)
    return unless Account.current.ticket_archival?
    archived_entry = Account.current.archived_tickets.from_non_archived_workspaces.find_by(display_id: tkt_display_id)
    Helpdesk::Archived::Ticket.get_sudo_archived_object(archived_entry) if archived_entry
  end
end
