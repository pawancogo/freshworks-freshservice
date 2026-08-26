class AddIndexWorkspaceOnEmailConfig < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE email_configs ADD workspace_id int(11),
    ADD INDEX index_email_configs_on_department_id_and_acc_and_ws (`department_id`, `account_id`, `workspace_id`),
    DROP INDEX index_email_configs_on_department_id_and_account_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE email_configs DROP workspace_id,
    DROP INDEX index_email_configs_on_department_id_and_acc_and_ws,
    ADD INDEX index_email_configs_on_department_id_and_account_id (`department_id`, `account_id`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
