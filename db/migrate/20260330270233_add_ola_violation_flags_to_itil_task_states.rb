# frozen_string_literal: true

class AddOlaViolationFlagsToItilTaskStates < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_task_states ADD COLUMN ola_violated boolean default false;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_task_states DROP COLUMN ola_violated;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
