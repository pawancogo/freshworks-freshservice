class AddScoreboardToWsPrivilege < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE workspace_privileges ADD scoreboard_level_id bigint(20);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE workspace_privileges drop scoreboard_level_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
