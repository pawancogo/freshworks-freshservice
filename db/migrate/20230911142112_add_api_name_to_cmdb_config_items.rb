class AddApiNameToCmdbConfigItems < ActiveRecord::Migration[5.2]

  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE cmdb_config_items add column api_name varchar(512),
                       add unique index index_cmdb_config_items_on_accid_workspace_apiname (account_id, workspace_id, api_name);"
     MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
     alter_table_sql = "ALTER TABLE cmdb_config_items drop column api_name,
                        drop index index_cmdb_config_items_on_accid_workspace_apiname;"
     MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end