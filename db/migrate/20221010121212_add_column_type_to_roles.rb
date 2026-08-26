class AddColumnTypeToRoles < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.execute_on_all_shards do |shard_name|
      alter_table_sql = "ALTER TABLE roles ADD COLUMN role_type tinyint DEFAULT 0 NOT NULL"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql,shards: [shard_name])
    end
  end

  def self.down
    Sharding.execute_on_all_shards do |shard_name|
      alter_table_sql = "ALTER TABLE roles DROP COLUMN role_type"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql,shards: [shard_name])
    end
  end
end

