class AddWorkspaceIdToStateFlow < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE state_flows ADD workspace_id int(11) default NULL,
    DROP INDEX index_state_flows_name_unique,
    add unique index index_state_flows_name_unique_ws (account_id, workspace_id  ,status, name, condition_data_value);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE state_flows drop workspace_id,
    DROP INDEX index_state_flows_name_unique_ws,
    add unique index index_state_flows_name_unique (account_id ,status, name, condition_data_value);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end