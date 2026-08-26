class CreateWorkspaceFieldTextData < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `workspace_field_text_data` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `workspace_id` bigint(20) NOT NULL,
      `workspace_form_id` bigint(20) NOT NULL,
      `blob` json DEFAULT NULL,
      PRIMARY KEY (`id`),
      KEY `index_workspace_field_data_on_account_id_and_workspace_id` (`account_id`,`workspace_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_unicode_ci"
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'workspace_field_text_data'
    })
  end

  def self.down
    drop_table_sql = 'DROP TABLE workspace_field_text_data'
    MigrationTemplates.execute!('alter_table', {
      sql: drop_table_sql })
  end
end
