class AlterAdminCannedResponsesContentToUtf8mb4 < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = 'ALTER TABLE admin_canned_responses MODIFY content TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin, MODIFY content_html TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'ALTER TABLE admin_canned_responses MODIFY content TEXT CHARACTER SET utf8 COLLATE utf8_unicode_ci, MODIFY content_html TEXT CHARACTER SET utf8 COLLATE utf8_unicode_ci'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
