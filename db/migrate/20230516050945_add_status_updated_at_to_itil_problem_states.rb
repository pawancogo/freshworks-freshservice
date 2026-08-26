class AddStatusUpdatedAtToItilProblemStates < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_problem_states ADD status_updated_at datetime;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_problem_states drop status_updated_at;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
