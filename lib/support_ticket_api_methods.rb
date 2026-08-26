module SupportTicketApiMethods

  include Bot::TicketMethods
  include ArchivalConcern
  protected

  def load_item
    @ticket = @item = Helpdesk::Ticket.from_non_archived_workspaces.from_portal_workspaces.includes([notes: [ :attachments_sharable, :user, :schema_less_note, :note_body, :attachments]]).find_by(display_id: params[:id]) || load_archived_lego_object(params[:id])
    error_response(:record_not_found) and return if @ticket.nil? && params[:format].eql?('json')
    # Using .dup as otherwise it references the same address quoting same values.
    @old_cc_hash = (@ticket and @ticket.cc_email_hash) ? @ticket.cc_email_hash.dup : Helpdesk::Ticket.default_cc_hash
    @item || raise(ActiveRecord::RecordNotFound)
  end

  def load_archived_lego_object(id = @item.display_id)
    return unless current_account.ticket_archival?
    archived_entry = current_account.archived_tickets.from_non_archived_workspaces.from_portal_workspaces.find_by(display_id: id)
    Helpdesk::Archived::Ticket.load_archived_associations(id, archived_entry) if archived_entry && load_archive_supported_actions.include?(action)
  end

  def load_reply_to_all_emails
    default_notes_count = "nmobile".eql?(params[:format])? 1 : 3
    @ticket_notes = @ticket.conversation_for_requester(nil,default_notes_count,[:user, :attachments, :schema_less_note, :cloud_files])
    reply_to_all_emails
  end

  def build_tickets
    @tickets = load_tickets || []
  end

  private

  def reply_to_all_emails
    if @ticket_notes.blank?
      @to_cc_emails = @ticket.reply_to_all_emails
    else
      cc_email_hash = @ticket.cc_email_hash
      @to_cc_emails = cc_email_hash && cc_email_hash[:cc_emails] ? cc_email_hash[:cc_emails] : []
    end
  end

  def load_archive_supported_actions
    [:show, :get_approver_details, :view_tab]
  end
end
