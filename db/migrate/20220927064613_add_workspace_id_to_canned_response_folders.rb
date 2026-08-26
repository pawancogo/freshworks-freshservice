class AddWorkspaceIdToCannedResponseFolders < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE ca_folders ADD workspace_id int(11),
    ADD INDEX index_ca_folders_on_account_id_ws_folder_type (`account_id`, `workspace_id`, `folder_type`),
    DROP INDEX index_ca_folders_on_account_id_folder_type;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE ca_folders drop workspace_id, DROP INDEX `index_ca_folders_on_account_id_ws_folder_type`,
    ADD INDEX index_ca_folders_on_account_id_folder_type (`account_id`, `folder_type`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end