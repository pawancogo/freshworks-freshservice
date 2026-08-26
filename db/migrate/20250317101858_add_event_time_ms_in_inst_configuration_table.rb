class AddEventTimeMsInInstConfigurationTable < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE instance_configurations ADD COLUMN event_time_ms bigint(20) DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE instance_configurations DROP COLUMN event_time_ms;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
 