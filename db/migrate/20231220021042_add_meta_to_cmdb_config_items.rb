class AddMetaToCmdbConfigItems < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE cmdb_config_items add column meta json DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE cmdb_config_items drop column meta"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
