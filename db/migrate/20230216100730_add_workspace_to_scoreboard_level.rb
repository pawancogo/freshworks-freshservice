class AddWorkspaceToScoreboardLevel < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE scoreboard_levels ADD workspace_id int(11) DEFAULT 2, ADD KEY `index_scoreboard_levels_on_acc_and_ws` (`account_id`, `workspace_id`), DROP INDEX `index_scoreboard_levels_on_account_id`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE scoreboard_levels drop workspace_id, ADD KEY `index_scoreboard_levels_on_account_id` (`account_id`), DROP INDEX `index_scoreboard_levels_on_acc_and_ws`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end