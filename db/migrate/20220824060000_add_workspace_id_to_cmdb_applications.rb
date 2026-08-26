class AddWorkspaceIdToCmdbApplications < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE cmdb_applications ADD COLUMN workspace_id INT(11), ADD INDEX index_cmdb_applications_on_account_workspace(account_id, workspace_id);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE cmdb_applications DROP INDEX index_cmdb_applications_on_account_workspace, DROP COLUMN workspace_id;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
