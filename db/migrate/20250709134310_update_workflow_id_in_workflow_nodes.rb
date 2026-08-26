# frozen_string_literal: true
class UpdateWorkflowIdInWorkflowNodes < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each(batch_size: 200, exception: false) do |account|
        Workflow::WorkflowNode.where(account_id: account.id, workflow_id: nil).includes(:event).find_each(batch_size: 50) do |node|
          node.delete and next unless node.event.present?
          node.workflow_id = node.event.workflow_id
          node.update_columns(workflow_id: node.event.workflow_id)
        end
      end
    end
  end
end
