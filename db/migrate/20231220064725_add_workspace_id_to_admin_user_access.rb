class AddWorkspaceIdToAdminUserAccess < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE admin_user_accesses ADD COLUMN workspace_id int(11) DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE admin_user_accesses DROP COLUMN workspace_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
