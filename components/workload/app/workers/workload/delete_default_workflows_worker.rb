# frozen_string_literal: true

module Workload
  class DeleteDefaultWorkflowsWorker < BaseWorker
    sidekiq_options queue: :workload_migration

    def perform(args)
      account = Account.current
      begin
        account.all_workflows.where(id: args[:workflow_ids]).find_each do |workflow|
          module_type = workflow.module_type.eql?('ittask') ? :task : workflow.module_type.to_sym
          SidekiqWorker.enqueue(DetachWorkflow, { event_ids: workflow.events.ids, account_id: account.id, module_type: module_type }) if workflow.events.present?
          delete_child_workflow(workflow.id)
          workflow.destroy
        end
      rescue => e
        Rails.logger.error "Error deleting wlm workflows for account: #{account.id} - #{e.inspect}"
      end
    end

    private

    def delete_child_workflow(workflow_id)
      child_workflow = Account.current.all_workflows.find_by(parent_id: workflow_id)
      return unless child_workflow
      child_workflow.update_columns(parent_id: nil)
    end
  end
end
