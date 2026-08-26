class AddWorkspaceToWorkflow < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE workflows ADD workspace_id int(11), ADD UNIQUE KEY `index_workflows_on_accid_wsid_modid_name_status` (`account_id`,`workspace_id`,`module_id`,`name`,`status`), DROP INDEX `index_workflows_on_account_id_module_id_name_status`, ADD KEY `index_workflows_on_accid_wsid_modid_position` (`account_id`,`workspace_id`,`module_id`,`position`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE workflow_events ADD workspace_id int(11), ADD KEY `index_workflow_events_on_accid_wsid_workflowid` (`account_id`,`workspace_id`,`workflow_id`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE workflows drop workspace_id, ADD UNIQUE KEY `index_workflows_on_account_id_module_id_name_status` (`account_id`,`module_id`,`name`,`status`), DROP INDEX `index_workflows_on_accid_wsid_modid_name_status`, DROP INDEX `index_workflows_on_accid_wsid_modid_position`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE workflow_events drop workspace_id, DROP INDEX `index_workflow_events_on_accid_wsid_workflowid`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
