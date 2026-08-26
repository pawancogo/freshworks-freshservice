class AlterIndexInWorkspacePrivileges < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE workspace_privileges
    DROP INDEX index_workspace_privileges_on_account_id_workspace_id_user_id;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE workspace_privileges
    ADD UNIQUE INDEX index_workspace_privileges_on_account_id_user_id_workspace_id (`account_id`, `user_id`, `workspace_id`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE workspace_privileges
    DROP INDEX index_workspace_privileges_on_account_id_user_id_workspace_id;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE workspace_privileges
    ADD UNIQUE INDEX index_workspace_privileges_on_account_id_workspace_idindex_workspace_privileges_on_account_id_workspace_id_user_id_user_id (`account_id`, `workspace_id`, `user_id`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
