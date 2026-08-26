class AddPrivilegeScopeToWorkspacePrivileges < ActiveRecord::Migration[5.2]
  shard :none
    def self.up
      alter_table_sql = "ALTER TABLE workspace_privileges ADD privilege_scope json DEFAULT NULL;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    end

    def self.down
      alter_table_sql = "ALTER TABLE workspace_privileges drop privilege_scope;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    end
end
