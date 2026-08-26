class AddResolutionTimeUpdatedAtToItilChangeStates < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE `itil_change_states` 
                      ADD COLUMN `resolution_time_updated_at` DATETIME,
                      ADD COLUMN `sla_timer_stopped_at` DATETIME;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end

  def self.down
    alter_table_sql = "ALTER TABLE `itil_change_states` DROP COLUMN `resolution_time_updated_at`, DROP COLUMN `sla_timer_stopped_at`;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
