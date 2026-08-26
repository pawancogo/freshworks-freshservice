class AddIndexToHelpdeskNotes < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE helpdesk_notes ADD INDEX idx_account_id_notable_type_notable_id_deleted_created_at(account_id,notable_type,notable_id,deleted,created_at);'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

  def self.down
    alter_table_sql = 'ALTER TABLE helpdesk_notes DROP INDEX idx_account_id_notable_type_notable_id_deleted_created_at;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
