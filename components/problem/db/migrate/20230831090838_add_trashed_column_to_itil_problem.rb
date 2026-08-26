# frozen_string_literal: true
class AddTrashedColumnToItilProblem < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql_add_columns = 'ALTER TABLE itil_problems ADD COLUMN trashed tinyint(1) DEFAULT false;'
    MigrationTemplates.execute!('alter_table', sql: sql_add_columns)
  end

  def self.down
    sql_delete_columns = 'ALTER TABLE itil_problems DROP COLUMN trashed;'
    MigrationTemplates.execute!('alter_table', sql: sql_delete_columns)
  end
end
