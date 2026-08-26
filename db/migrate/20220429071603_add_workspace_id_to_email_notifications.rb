class AddWorkspaceIdToEmailNotifications < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE email_notifications ADD workspace_id int(11) default NULL,
    ADD UNIQUE KEY `index_email_notifications_on_acc_and_notification_type_and_ws` (`account_id`,`workspace_id`,`notification_type`),
    DROP INDEX `index_email_notifications_on_account_id_and_notification_type`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE email_notifications drop workspace_id,
    DROP INDEX `index_email_notifications_on_acc_and_notification_type_and_ws`,
    ADD UNIQUE KEY `index_email_notifications_on_account_id_and_notification_type` (`account_id`,`notification_type`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end