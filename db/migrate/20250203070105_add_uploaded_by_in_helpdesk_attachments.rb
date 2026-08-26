class AddUploadedByInHelpdeskAttachments < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    sql_add_columns = "ALTER TABLE helpdesk_attachments ADD COLUMN uploaded_by BIGINT(20) DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: sql_add_columns)
  end

  def self.down
    sql_add_columns = "ALTER TABLE helpdesk_attachments DROP COLUMN uploaded_by;"
    MigrationTemplates.execute!("alter_table", sql: sql_add_columns)
  end
end
