# frozen_string_literal: true
class AddTrashedColumnToItilRelease < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql_add_columns = 'ALTER TABLE itil_releases ADD COLUMN trashed tinyint(1) DEFAULT false;'
    MigrationTemplates.execute!('alter_table', sql: sql_add_columns)
  end

  def self.down
    sql_delete_columns = 'ALTER TABLE itil_releases DROP COLUMN trashed;'
    MigrationTemplates.execute!('alter_table', sql: sql_delete_columns)
  end
end
