class RevertIndexWorkflowEvents < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    drop_new_index = "ALTER TABLE workflow_events
    DROP INDEX index_workflow_events_on_account_id_and_workflow_id_and_wf_node;"
    add_old_index = "ALTER TABLE workflow_events
    ADD INDEX index_workflow_events_on_account_id_and_workflow_id (`account_id`, `workflow_id`);"
    MigrationTemplates.execute!('alter_table', sql: drop_new_index)
    MigrationTemplates.execute!('alter_table', sql: add_old_index)
  end

  def self.down
    drop_old_index = "ALTER TABLE workflow_events
    DROP INDEX index_workflow_events_on_account_id_and_workflow_id;"
    add_new_index = "ALTER TABLE workflow_events
    ADD INDEX index_workflow_events_on_account_id_and_workflow_id_and_wf_node (`account_id`, `workflow_id`, `wf_node`);"
    MigrationTemplates.execute!('alter_table', sql: drop_old_index)
    MigrationTemplates.execute!('alter_table', sql: add_new_index)
  end
end
