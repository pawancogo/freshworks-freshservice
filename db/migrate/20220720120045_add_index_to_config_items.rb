class AddIndexToConfigItems < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE cmdb_config_items
    ADD INDEX index_cmdb_config_items_on_account_id_and_user_id (`account_id`, `user_id`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE cmdb_config_items
    DROP INDEX index_cmdb_config_items_on_account_id_and_user_id;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

end