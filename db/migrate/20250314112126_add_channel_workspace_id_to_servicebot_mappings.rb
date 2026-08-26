class AddChannelWorkspaceIdToServicebotMappings < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_column_sql = "ALTER TABLE servicebot_mappings ADD COLUMN channel_workspace_id varchar(255) DEFAULT NULL;"
    MigrationTemplates.execute!('alter_table', sql: create_column_sql)
  end

  def self.down
    drop_column_sql = 'ALTER TABLE servicebot_mappings DROP COLUMN channel_workspace_id;'
    MigrationTemplates.execute!('alter_table', sql: drop_column_sql)
  end
end
