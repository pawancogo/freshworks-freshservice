# frozen_string_literal: true
class AddIsDiscoveryEnabledToCmdbConfigItems < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE cmdb_config_items ADD COLUMN is_discovery_enabled BOOLEAN DEFAULT true;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE cmdb_config_items DROP COLUMN is_discovery_enabled;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
