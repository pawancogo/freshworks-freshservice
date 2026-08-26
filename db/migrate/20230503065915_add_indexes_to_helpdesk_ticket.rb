class AddIndexesToHelpdeskTicket < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    begin
      # Prod / Staging migration will be done via lhm
      alter_table_sql = "ALTER TABLE helpdesk_tickets DROP INDEX index_account_id_and_created_at_and_id, DROP INDEX index_account_id_and_due_by_and_id, DROP INDEX index_status_account_id_created, DROP INDEX index_account_id_and_updated_at_and_id, ADD INDEX index_accid_created_workspace_id_and_id(account_id, created_at, workspace_id, id), ADD INDEX index_accid_due_by_workspace_id_and_id(account_id, due_by, workspace_id, id ), ADD INDEX index_status_account_id_created_and_workspace_id(account_id, status, created_at, workspace_id), ADD INDEX index_accid_updated_at_workspace_id_and_id(account_id, updated_at, workspace_id, id);"
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      Rails.logger.debug "Exception occurred #{e.message}"
    end 
  end

  def self.down
    begin
      alter_table_sql = "ALTER TABLE helpdesk_tickets ADD INDEX index_account_id_and_created_at_and_id(account_id, created_at, id), ADD INDEX index_account_id_and_due_by_and_id(account_id, due_by, id), ADD INDEX index_status_account_id_created(account_id, status, created_at), ADD INDEX index_account_id_and_updated_at_and_id(account_id, updated_at, id), DROP INDEX index_accid_created_workspace_id_and_id, DROP INDEX index_accid_due_by_workspace_id_and_id, DROP INDEX index_status_account_id_created_and_workspace_id, DROP INDEX index_accid_updated_at_workspace_id_and_id;"
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      Rails.logger.debug "Exception occurred #{e.message}"
    end
  end
end