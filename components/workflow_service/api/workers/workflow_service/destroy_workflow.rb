# frozen_string_literal: true
module WorkflowService
  class DestroyWorkflow < BaseWorker
    sidekiq_options queue: :workflow_restore_operations
    attr_reader :workflow_ids

    def perform(args)
      Thread.current[:client_ip] = args[:client_ip]
      Account.current.users.find(args[:current_user_id]).make_current
      Account.current.workspaces_from_cache_by_display_ids.fetch(args[:workspace_id].to_i, Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id]).make_current
      @workflow_ids = args[:wf_ids]
      send(args[:action])
    end

    private

    def perform_destroy_all
      Workspace.current.ws_all_workflows.deleted_workflows.in_batches(of: 200).each do |batch|
        batch.each do |workflow|
          Rails.logger.info("workflow hard delete failed - #{workflow.account_id} - #{workflow.id}") unless workflow.destroy
        end
      end
    end

    def perform_destroy_with_ids
      Workspace.current.ws_all_workflows.deleted_workflows.where(id: workflow_ids).each do |wf|
        Rails.logger.info("workflow hard delete failed - #{wf.account_id} - #{wf.id}") unless wf.destroy
      end
    end
  end
end
