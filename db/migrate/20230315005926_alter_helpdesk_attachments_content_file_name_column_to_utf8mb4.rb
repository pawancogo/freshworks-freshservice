# frozen_string_literal: true

class AlterHelpdeskAttachmentsContentFileNameColumnToUtf8mb4 < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    sql = 'ALTER TABLE helpdesk_attachments MODIFY content_file_name varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'ALTER TABLE helpdesk_attachments MODIFY content_file_name varchar(255) CHARACTER SET utf8 COLLATE utf8_unicode_ci DEFAULT NULL'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
