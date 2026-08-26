class AddWorkspaceIdToConfigItem < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE cmdb_config_items
    ADD COLUMN workspace_id int(11) DEFAULT NULL,
    ADD INDEX index_cmdb_config_items_on_account_id_and_workspace_id (`account_id`, `workspace_id`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE cmdb_config_items
    DROP COLUMN workspace_id,
    DROP INDEX index_cmdb_config_items_on_account_id_and_workspace_id"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

end
