# frozen_string_literal: true
module WorkflowService
  class RestoreWorkflow < BaseWorker
    sidekiq_options queue: :workflow_restore_operations

    def perform(args)
      args.deep_symbolize_keys!
      set_current_instances(args)
      restore_deleted_workflows(args[:wf_ids])
    end

    private

    def set_current_instances(args)
      Thread.current[:client_ip] = args[:client_ip]
      Account.current.users.find(args[:current_user_id]).make_current
      Account.current.workspaces_from_cache_by_display_ids.fetch(
        args[:workspace_id].to_i, Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id]
      ).make_current
    end

    def restore_deleted_workflows(wf_ids)
      Workspace.current.ws_all_workflows.deleted_workflows.where(id: wf_ids).each do |wf|
        wf.safe_send(:set_api_name)
        update_args = { deleted: false }
        update_args[:status] = Workflow::STATES[:draft] if wf.subflow? && wf.inactive?
        Rails.logger.info("workflow restoration failed - #{wf.account_id} - #{wf.id}") unless wf.update(update_args)
      end
    end
  end
end
