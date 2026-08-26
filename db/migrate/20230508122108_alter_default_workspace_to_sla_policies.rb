class AlterDefaultWorkspaceToSlaPolicies < ActiveRecord::Migration[5.2]
  shard :none

  def self.up    
    alter_table_sql = "ALTER TABLE sla_policies MODIFY COLUMN workspace_id int(11) DEFAULT 2;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    # to update existing records
    alter_table_sql = "UPDATE sla_policies SET workspace_id = 2 WHERE workspace_id IS NULL;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE sla_policies MODIFY COLUMN workspace_id int(11) DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "UPDATE sla_policies SET workspace_id = NULL WHERE workspace_id = 2;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
