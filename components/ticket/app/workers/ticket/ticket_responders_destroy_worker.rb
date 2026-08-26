# frozen_string_literal: true

module Ticket
  class TicketRespondersDestroyWorker < BaseWorker
    sidekiq_options queue: :scripts, retry: 3

    # This worker gets invoked in these cases:
    #   1. Ocs schedule id being removed
    #   2. Individual group being deleted
    #     In above two cases we would want removal activities and ep to be triggered.
    #   3. Workspace being deleted.
    #     When workspace gets deleted we invoke OCS workspace delete api, but at the same time it destroys
    #     the associated groups sequentially and this worker gets invoked and as a result of group destroy callback.
    #     In this case we would not Ep or activities to be triggered.
    #     To identify wether the worker is invoked at the back of workspace deletion, we will
    #     check workspace is archived or not.

    def perform(args)
      Rails.logger.info("Destroying ticket responders for #{args}")
      args[:object_type] = :group if args[:object_type].blank?
      (args[:object_type] == :group) ? destroy_groups(args) : destroy_users(args)
    end

    private

    def destroy_users(args)
      Helpdesk::TicketResponder.where(object_id: args[:object_id], object_type: args[:object_type])
                               .includes(:ticket).find_in_batches(batch_size: 100) do |responders|
        responders.each do |responder|
          create_removal_activity(args, responder, args[:object_type])
        end
        Helpdesk::TicketResponder.where(id: responders, object_type: args[:object_type]).delete_all
      end
    end

    def destroy_groups(args)
      workspace = Account.current.workspaces.find_by(display_id: args[:workspace_id])
      return if workspace.nil?
      object_id = args[:object_id] || args[:group_id]
      Helpdesk::TicketResponder.where(object_id: object_id, object_type: args[:object_type])
                               .includes(:ticket).find_in_batches(batch_size: 100) do |responders|
        responders.each do |responder_group|
          create_removal_activity(args, responder_group, args[:object_type])
          trigger_ep(responder_group, args[:ocs_schedule_id])
        end
        Helpdesk::TicketResponder.where(id: responders, object_type: args[:object_type]).delete_all
      end
    end

    def trigger_ep(responder, resp_schedule_id)
      destroy_params = {
        account_id: responder.account_id,
        resp_schedule_id: resp_schedule_id,
        incident_id: responder.ticket_id,
        transaction_type: :destroy,
        timestamp: DateTime.now.strftime('%Q').to_i
      }
      SidekiqWorker.enqueue(Ocs::IncidentNotificationsWorker, destroy_params)
    end

    def create_removal_activity(args, responder, object_type)
      tkt = responder.ticket
      object_id = args[:object_id] || args[:group_id]
      object_name = args[:object_name] || args[:group_name]
      tkt.process_ticket_responder_changes(removed: [{
        id: object_id, name: object_name, type: object_type.to_s
      }])
      tkt.collect_model_changes_v2
      tkt.push_to_central_v2
    end
  end
end
