# frozen_string_literal: true
class AddDeactivateToAssignmentPolicies < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = <<~SQL
      ALTER TABLE assignment_policies 
      ADD COLUMN deactivated BOOLEAN DEFAULT FALSE;
    SQL
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = <<~SQL
      ALTER TABLE assignment_policies 
      DROP COLUMN deactivated;
    SQL
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
