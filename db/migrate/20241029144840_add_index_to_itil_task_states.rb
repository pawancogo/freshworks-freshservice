class AddIndexToItilTaskStates < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE itil_task_states ADD INDEX idx_ola_timer_policy_escalated (ola_timer_stopped_at,ola_policy_id, isescalated);'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

  def self.down
    alter_table_sql = 'ALTER TABLE itil_task_states DROP INDEX idx_ola_timer_policy_escalated;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
