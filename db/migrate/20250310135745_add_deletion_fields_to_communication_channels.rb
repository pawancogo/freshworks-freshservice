# frozen_string_literal: true
class AddDeletionFieldsToCommunicationChannels < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE communication_channels
      ADD COLUMN is_deleted BOOLEAN DEFAULT false,
      ADD COLUMN deleted_at DATETIME DEFAULT NULL,
      ADD COLUMN deleted_by BIGINT(20);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE communication_channels
      DROP COLUMN is_deleted,
      DROP COLUMN deleted_at,
      DROP COLUMN deleted_by;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
