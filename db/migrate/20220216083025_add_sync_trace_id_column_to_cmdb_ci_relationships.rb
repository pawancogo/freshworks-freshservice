# frozen_string_literal: true
class AddSyncTraceIdColumnToCmdbCiRelationships < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE cmdb_ci_relationships ADD COLUMN sync_trace_id VARCHAR(255) DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE cmdb_ci_relationships DROP COLUMN sync_trace_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
