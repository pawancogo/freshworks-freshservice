# frozen_string_literal: true
module Ticket::TicketCommonMethods
  def enqueue_bg_jobs_for_bulk_actions
    RequestStore.store[:ticket_bulk_closure] = true
    @ticket_ids = []
    yield
    RequestStore.store[:ticket_bulk_closure] = false
  end

  def enqueue_move_workspace_job
    @ticket_ids = []
    yield
    return if @ticket_ids.blank?
    SidekiqWorker.enqueue(Itil::MoveWorkspace, entity_ids: @ticket_ids,
      entity_type: cname, move_ws_params: params[cname])
  end

  private

  def notification_not_required?
    (!params[:save_and_close].blank?) || disable_notification? ||
    (params[:action] == 'quick_assign' && params[:assign] == 'status' && disable_notification?)
  end

  def disable_notification?
    params[:disable_notification] && params[:disable_notification].to_s.to_bool
  end
end
