class AddEndOfLifeToConfigItems < ActiveRecord::Migration[5.2]

  shard :none

  def self.up
    alter_query = "ALTER TABLE cmdb_config_items ADD COLUMN end_of_life date DEFAULT NULL"
    MigrationTemplates.execute!('alter_table', sql: alter_query)
  end

  def self.down  
    alter_query = "ALTER TABLE cmdb_config_items DROP COLUMN end_of_life"
    MigrationTemplates.execute!('alter_table', sql: alter_query)
  end
end
