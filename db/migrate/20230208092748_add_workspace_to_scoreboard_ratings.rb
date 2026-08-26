class AddWorkspaceToScoreboardRatings < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE scoreboard_ratings ADD workspace_id int(11) DEFAULT 2, ADD KEY `index_scoreboard_ratings_on_acc_and_resolution_speed_and_ws` (`account_id`, `resolution_speed`, `workspace_id`), DROP INDEX `index_scoreboard_ratings_on_account_id_and_resolution_speed`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE scoreboard_ratings drop workspace_id, ADD KEY `index_scoreboard_ratings_on_account_id_and_resolution_speed` (`account_id`, `resolution_speed`), DROP INDEX `index_scoreboard_ratings_on_acc_and_resolution_speed_and_ws`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end