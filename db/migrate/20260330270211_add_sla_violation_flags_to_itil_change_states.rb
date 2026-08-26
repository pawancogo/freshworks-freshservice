# frozen_string_literal: true

class AddSlaViolationFlagsToItilChangeStates < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_change_states ADD COLUMN sla_violated boolean default false;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_change_states DROP COLUMN sla_violated;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
