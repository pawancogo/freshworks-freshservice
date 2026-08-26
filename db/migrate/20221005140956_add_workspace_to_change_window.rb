class AddWorkspaceToChangeWindow < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_change_windows ADD workspace_id int(11),
    ADD INDEX index_itil_change_windows_on_acc_ws_and_change_event_id (`account_id`, `workspace_id`, `change_event_id`) USING BTREE,
    DROP INDEX index_itil_change_windows_on_account_id_and_change_event_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_change_windows drop workspace_id, DROP INDEX `index_itil_change_windows_on_acc_ws_and_change_event_id`,
    ADD INDEX index_itil_change_windows_on_account_id_and_change_event_id (`account_id`, `change_event_id`) USING BTREE;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
