class AddWorkspaceToPersonalisedColumns < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE personalised_columns_views ADD COLUMN workspace_id int(11), ADD UNIQUE KEY `index_per_col_views_acc_id_user_id_filter_type_id_filter_id_ws` (`account_id`, `user_id`, `filter_type_id`, `filter_id`, `workspace_id`), DROP INDEX `index_per_col_views_account_id_user_id_filter_type_id_filter_id`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE personalised_columns_views DROP COLUMN workspace_id, DROP INDEX `index_per_col_views_acc_id_user_id_filter_type_id_filter_id_ws`, ADD UNIQUE KEY `index_per_col_views_account_id_user_id_filter_type_id_filter_id` (`account_id`, `user_id`, `filter_type_id`, `filter_id`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
