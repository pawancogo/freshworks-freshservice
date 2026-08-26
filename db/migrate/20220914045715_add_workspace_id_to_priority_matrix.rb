class AddWorkspaceIdToPriorityMatrix < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE priority_matrix ADD workspace_id int(11),
    ADD impact_switch tinyint(1),
    ADD INDEX index_priority_matrix_acc_ws (`account_id`, `workspace_id`),
    DROP INDEX index_priority_matrix_on_account_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE priority_matrix drop workspace_id,
    drop impact_switch,
    DROP INDEX `index_priority_matrix_acc_ws`,
    ADD INDEX index_priority_matrix_on_account_id (`account_id`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
