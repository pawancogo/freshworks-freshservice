class AddIndexAndPartitionToEmailNotifications < ActiveRecord::Migration[6.1]
  shard :none

  def self.up

    alter_table_sql = 'ALTER TABLE email_notifications ADD INDEX idx_email_notifications_on_account_id_and_workspace_id(account_id,workspace_id);'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})

    alter_table_sql = 'ALTER TABLE email_notifications 
      PARTITION BY HASH(account_id) 
      PARTITIONS 128;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

  def self.down
    alter_table_sql = 'ALTER TABLE email_notifications 
      REMOVE PARTITIONING;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})

    alter_table_sql = 'ALTER TABLE email_notifications DROP INDEX idx_email_notifications_on_account_id_and_workspace_id;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end