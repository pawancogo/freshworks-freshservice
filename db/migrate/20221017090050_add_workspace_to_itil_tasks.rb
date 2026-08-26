# frozen_string_literal: true
class AddWorkspaceToItilTasks < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE itil_tasks ADD workspace_id int(11) DEFAULT 2, 
    ADD INDEX index_itil_tasks_on_account_id_ws_id (`account_id`, `workspace_id`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_tasks drop workspace_id,
    DROP INDEX `index_itil_tasks_on_account_id_ws_id`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
