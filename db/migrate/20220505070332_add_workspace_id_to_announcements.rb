class AddWorkspaceIdToAnnouncements < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE topics
    ADD COLUMN workspace_id int(11) DEFAULT NULL,
    ADD INDEX index_topics_on_account_and_workspace_id (account_id, workspace_id)"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE topics
    DROP COLUMN workspace_id,
    DROP INDEX index_topics_on_account_and_workspace_id"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
