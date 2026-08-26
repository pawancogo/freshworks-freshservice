class AddAgentTypeToAgents < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql_add_column = "ALTER TABLE agents ADD COLUMN agent_type TINYINT UNSIGNED DEFAULT 1 NOT NULL;"
    MigrationTemplates.execute!("alter_table", sql: sql_add_column)
    Sharding.run_on_all_shards do
      ActiveRecord::Base.connection.execute("insert ignore into schema_migrations values ('20250624080200')")
    end
  end

  def self.down
    sql_remove_column = "ALTER TABLE agents DROP COLUMN agent_type;"
    MigrationTemplates.execute!("alter_table", sql: sql_remove_column)
    Sharding.run_on_all_shards do
      ActiveRecord::Base.connection.execute("delete from schema_migrations where version='20250624080200'")
    end
  end
end
