class AddIndexToHelpdesktickets < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE helpdesk_tickets ADD INDEX idx_account_id_workspace_id_spam_deleted_updated_at(account_id,workspace_id,spam,deleted,updated_at);'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

  def self.down
    alter_table_sql = 'ALTER TABLE helpdesk_tickets DROP INDEX idx_account_id_workspace_id_spam_deleted_updated_at;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
