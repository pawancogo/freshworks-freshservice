class ChangeContentFileSizeHelpdeskAttachments < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE helpdesk_attachments MODIFY COLUMN content_file_size BIGINT UNSIGNED;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE helpdesk_attachments MODIFY COLUMN content_file_size INT;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
