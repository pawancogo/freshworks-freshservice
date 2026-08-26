class AddWorkspaceToSupportScores < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE support_scores ADD workspace_id int(11) DEFAULT 2;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE support_scores drop workspace_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
