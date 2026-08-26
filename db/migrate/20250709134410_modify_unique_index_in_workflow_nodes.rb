# frozen_string_literal: true
class ModifyUniqueIndexInWorkflowNodes < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    alter_table_sql = <<-SQL
      ALTER TABLE workflow_nodes
      DROP INDEX index_workflow_nodes_on_acc_id_and_event_id_and_wf_node,
      ADD UNIQUE INDEX index_workflow_nodes_on_acc_id_and_workflow_id_and_wf_node(account_id, workflow_id, wf_node),
      ADD INDEX index_workflow_nodes_on_acc_id_and_event_id_and_wf_node(account_id, wf_event_id, wf_node),
      ADD INDEX index_workflow_nodes_on_acc_id_and_subflow_def_id_and_wf_node(account_id, subflow_def_id, wf_node);
    SQL
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

  def self.down
    alter_table_sql = <<-SQL
      ALTER TABLE workflow_nodes
      DROP INDEX index_workflow_nodes_on_acc_id_and_workflow_id_and_wf_node,
      DROP INDEX index_workflow_nodes_on_acc_id_and_event_id_and_wf_node,
      DROP INDEX index_workflow_nodes_on_acc_id_and_subflow_def_id_and_wf_node,
      ADD UNIQUE INDEX index_workflow_nodes_on_acc_id_and_event_id_and_wf_node(account_id, wf_event_id, wf_node);
    SQL
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
