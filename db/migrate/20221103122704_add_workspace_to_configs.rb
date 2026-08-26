class AddWorkspaceToConfigs < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE configs ADD COLUMN workspace_id int(11), ADD UNIQUE KEY `index_on_acc_id_ctype_ws` (`account_id`, `config_type`, `workspace_id`), DROP INDEX `index_on_account_id_config_type`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE configs DROP COLUMN workspace_id, DROP INDEX `index_on_acc_id_ctype_ws`, ADD UNIQUE KEY `index_on_account_id_config_type` (`account_id`, `config_type`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end