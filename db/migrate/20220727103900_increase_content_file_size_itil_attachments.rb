class IncreaseContentFileSizeItilAttachments < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_attachments MODIFY COLUMN content_file_size BIGINT UNSIGNED;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_attachments MODIFY COLUMN content_file_size int(11);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

end
