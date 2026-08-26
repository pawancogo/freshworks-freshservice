class AddIndexOnEmailNotifications < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE email_notifications DROP INDEX index_email_notifications_on_acc_and_notification_type_and_ws,
ADD UNIQUE INDEX index_email_notifications_on_acc_and_notification_type_and_ws(`account_id`, `notification_type`, `workspace_id`),
DROP PRIMARY KEY, ADD PRIMARY KEY (id, account_id);"
    MigrationTemplates.execute!("alter_table", {sql: alter_table_sql, table_name: "email_notifications"})
    end

  def self.down
    alter_table_sql = "ALTER TABLE email_notifications DROP INDEX index_email_notifications_on_acc_and_notification_type_and_ws,
ADD UNIQUE INDEX index_email_notifications_on_acc_and_notification_type_and_ws(`account_id`, `workspace_id`, `notification_type`),
DROP PRIMARY KEY, ADD PRIMARY KEY (id);"
    MigrationTemplates.execute!("alter_table", {sql: alter_table_sql, table_name: "email_notifications"})
  end
end