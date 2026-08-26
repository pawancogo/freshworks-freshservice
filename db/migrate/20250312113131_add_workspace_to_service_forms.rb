class AddWorkspaceToServiceForms < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE service_forms ADD workspace_id INT(11);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE service_forms drop workspace_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
