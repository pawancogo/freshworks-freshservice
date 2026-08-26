# frozen_string_literal: true
class Ticket::TicketAttachmentsController < AttachmentsController
  include BusinessRules::ExecControllerMethods

  before_action :check_business_rules, only: :destroy

  private

  # rubocop:disable Metrics/AbcSize
  def check_destroy_permission
    @attachable = @item.attachable
    if params[:ticket_id].present?
      return render_request_error(:cant_perform_action_on_archived_ticket, 403) if @attachable.archive_ticket?
      return render_ent_error if @attachable.display_id != params[:ticket_id].to_i
      current_user.has_ticket_permission?(@attachable) && current_user.privilege?(:edit_ticket_properties, @attachable)
    else
      # flow for conversations
      return render_ent_error if @attachable.id != params[:conversation_id].to_i
      ticket = @attachable.notable
      return render_request_error(:cant_perform_action_on_archived_ticket, 403) if ticket.archive_ticket?
      current_user.has_ticket_permission?(ticket) && delete_note_attachment?(@attachable) && !@attachable.document?
    end
  end
  # rubocop:enable Metrics/AbcSize

  def render_ent_error
    render_request_error(:attachment_entity_mismatch, 403)
  end

  def check_business_rules
    return unless params[:ticket_id].present?
    new_ids = @attachable.attachments.ids
    new_ids.delete(@item.id)
    validate_business_rules(:agent, :edit_form, {attachments: new_ids}, nil, @attachable, true, @item.class.name)
  end

  # TODO: Check if this is used
  def render_business_rule_error
    render_errors(@attachable.errors)
  end
end
