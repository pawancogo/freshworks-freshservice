# frozen_string_literal: true
class AddSourceAccountIdToCmdbSourceMappings < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE cmdb_source_mappings ADD COLUMN source_account_id VARCHAR(255) DEFAULT NULL;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE cmdb_source_mappings DROP COLUMN source_account_id;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
