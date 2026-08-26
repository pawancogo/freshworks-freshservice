# frozen_string_literal: true

class AddSlaViolationFlagsToItilProblemStates < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_problem_states ADD COLUMN sla_violated boolean default false;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_problem_states DROP COLUMN sla_violated;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
