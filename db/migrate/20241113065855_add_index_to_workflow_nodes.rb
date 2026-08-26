class AddIndexToWorkflowNodes < ActiveRecord::Migration[6.1]
 shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE workflow_nodes ADD INDEX idx_account_id_wf_event_id_wf_node(account_id,wf_event_id,wf_node);'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

  def self.down
    alter_table_sql = 'ALTER TABLE workflow_nodes DROP INDEX idx_account_id_wf_event_id_wf_node;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

end
