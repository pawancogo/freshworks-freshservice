class AddWorkspaceToCredentials < ActiveRecord::Migration[5.2]
shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_credentials ADD workspace_id int(11), ADD UNIQUE KEY `index_itil_credentials_on_accid_ws_id_name` (`account_id`, `workspace_id`, `name`), DROP INDEX `index_itil_credentials_on_acc_id_name`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_credentials drop workspace_id, ADD UNIQUE KEY `index_itil_credentials_on_acc_id_name` (`account_id`, `name`), DROP INDEX `index_itil_credentials_on_accid_ws_id_name`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
