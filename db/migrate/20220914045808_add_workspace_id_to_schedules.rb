class AddWorkspaceIdToSchedules < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_schedules ADD COLUMN workspace_id int(11) DEFAULT NULL,
    ADD INDEX index_itil_schedules_on_acc_status_ws (`account_id`, `status`, `workspace_id`),
    DROP INDEX index_itil_schedules_on_account_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_schedules DROP COLUMN workspace_id,
    DROP INDEX `index_itil_schedules_on_acc_status_ws`,
    ADD INDEX index_itil_schedules_on_account_id (`account_id`, `status`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end