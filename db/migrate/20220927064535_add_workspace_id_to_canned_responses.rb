class AddWorkspaceIdToCannedResponses < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE admin_canned_responses ADD workspace_id int(11),
    ADD INDEX index_ca_responses_on_account_id_ws_fid_title (`account_id`, `workspace_id`, `folder_id`,`title`(20)),
    DROP INDEX Index_ca_responses_on_account_id_folder_id_and_title;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE admin_canned_responses drop workspace_id, DROP INDEX `index_ca_responses_on_account_id_ws_fid_title`,
    ADD INDEX Index_ca_responses_on_account_id_folder_id_and_title (`account_id`,`folder_id`,`title`(20));"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end