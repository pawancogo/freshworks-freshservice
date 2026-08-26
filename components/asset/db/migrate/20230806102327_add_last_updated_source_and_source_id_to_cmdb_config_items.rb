# frozen_string_literal: true
class AddLastUpdatedSourceAndSourceIdToCmdbConfigItems < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE cmdb_config_items ADD COLUMN last_updated_source VARCHAR(255) DEFAULT NULL, ADD COLUMN last_updated_source_id BIGINT(20) DEFAULT NULL;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE cmdb_config_items DROP COLUMN last_updated_source, DROP COLUMN last_updated_source_id;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
