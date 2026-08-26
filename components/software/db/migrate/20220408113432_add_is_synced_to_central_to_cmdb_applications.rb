# frozen_string_literal: true
class AddIsSyncedToCentralToCmdbApplications < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE cmdb_applications ADD COLUMN is_synced_to_central tinyint(1) DEFAULT 1 NOT NULL'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE cmdb_applications DROP COLUMN is_synced_to_central'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
