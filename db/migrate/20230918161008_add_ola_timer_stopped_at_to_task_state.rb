# frozen_string_literal: true
class AddOlaTimerStoppedAtToTaskState < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql = "ALTER TABLE itil_task_states ADD COLUMN ola_timer_stopped_at datetime DEFAULT NULL,
                                                      ADD COLUMN closed_at datetime DEFAULT NULL;"
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      Rails.logger.error "Exception in adding column to itil_task_states: #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = "ALTER TABLE itil_task_states DROP COLUMN ola_timer_stopped_at,
                                                      DROP COLUMN closed_at;"
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      Rails.logger.error "Exception in dropping column to itil_task_states: #{e.message}"
    end
  end
end
