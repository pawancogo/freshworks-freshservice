# frozen_string_literal: true
class TicketNudge
  CONVERSATION_COUNT = 2
  MIN_TICKET_COUNT = 2

  def initialize
    @account = Account.current
    @user = User.current
  end

  def nudge_ticket_summary?
    return false unless user_with_copilot_abilities?
    tickets_with_min_conv? && tickets.with_ticket_summary.count <= MIN_TICKET_COUNT
  end

  def nudge_reply_suggester?
    return false unless user_with_copilot_abilities?
    tickets_with_min_conv? && tickets.with_reply_suggester.count <= MIN_TICKET_COUNT
  end

  def nudge_resolution_note?
    return false unless user_with_copilot_abilities?
    resolved_and_closed_tickets.count > MIN_TICKET_COUNT && resolved_and_closed_tickets.with_resolution_notes(@user).count <= MIN_TICKET_COUNT
  end

  def nudge_mandate_resolution_note?
    manage_bussiness_rules? && workspace_note_unmandated?
  end

  def note_mandated_for_primary_workspace?
    Workspace.primary_workspace.resolution_note_mandated?
  end

  def note_mandated_for_workspaces?
    @account.global_workspace_from_cache.resolution_note_mandated? || note_mandated_for_primary_workspace?
  end

  private

  def tickets
    @tickets ||= @account.tickets.assigned_to(@user).created_in(1.month.ago)
  end

  def user_with_copilot_abilities?
    return @user_with_copilot_abilities if defined?(@user_with_copilot_abilities)
    @user_with_copilot_abilities = @user.copilot_abilities_role?
  end

  def manage_bussiness_rules?
    workspace_ids = @account.workspaces.single_workspace_mode ? [Workspace.primary_workspace.display_id] : [@account.global_workspace_from_cache.display_id, Workspace.primary_workspace.display_id]
    workspace_ids.any? { |id| @user.privilege?(:manage_dispatch_rules, nil, options: { workspace_id: id }) }
  end

  def workspace_note_unmandated?
    @account.workspaces.single_workspace_mode ? !note_mandated_for_primary_workspace? : !note_mandated_for_workspaces?
  end

  def tickets_with_min_conv?
    return @tickets_with_min_conv if defined?(@tickets_with_min_conv)
    @tickets_with_min_conv = tickets.with_conversations(CONVERSATION_COUNT).pluck('helpdesk_tickets.id').count > MIN_TICKET_COUNT
  end

  def resolved_and_closed_tickets
    @resolved_and_closed_tickets ||= tickets.resolved_and_closed_tickets
  end
end
