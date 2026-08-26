# frozen_string_literal: true
class AddParentTypeToHelpdeskAttachments < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE helpdesk_attachments
      ADD COLUMN parent_type VARCHAR(255) DEFAULT NULL,
      ADD INDEX index_helpdesk_attachments_on_account_attachable_parent (account_id, attachable_id, attachable_type, parent_type);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    # Drop index first
    alter_table_sql = 'ALTER TABLE helpdesk_attachments
      DROP INDEX index_helpdesk_attachments_on_account_attachable_parent,
      DROP COLUMN parent_type;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
