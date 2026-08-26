class AddIndexToHelpdeskAttachments < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE helpdesk_attachments ADD INDEX idx_account_id_attachable_type_created_at(account_id,attachable_type(35),created_at);'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

  def self.down
    alter_table_sql = 'ALTER TABLE helpdesk_attachments DROP INDEX idx_account_id_attachable_type_created_at;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

end
