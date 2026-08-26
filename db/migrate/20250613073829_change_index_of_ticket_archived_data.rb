class ChangeIndexOfTicketArchivedData < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    begin
      alter_table_sql = "ALTER TABLE ticket_archived_data
                          DROP INDEX index_category_and_account_id_created_at,
                          DROP INDEX index_ticket_archived_data_on_account_id_and_display_id,
                          DROP INDEX index_group_id_and_account_id_created_at,
                          DROP INDEX index_requester_id_and_account_id_updated_at,
                          DROP INDEX index_account_id_and_responder_id_and_status_created_at,
                          DROP INDEX index_department_id_account_id_created_at,
                          ADD INDEX index_account_id_category_and_created_at(account_id, category, created_at),
                          ADD UNIQUE INDEX index_ticket_archived_data_on_account_id_and_display_id(account_id, display_id),
                          ADD INDEX index_account_id_group_id_and_created_at(account_id, group_id, created_at),
                          ADD INDEX index_account_id_requester_id_and_updated_at(account_id, requester_id, updated_at),
                          ADD INDEX index_account_id_responder_id_status_and_created_at(account_id, responder_id, created_at, status),
                          ADD INDEX index_account_id_department_id_and_created_at(account_id, department_id_value, created_at)"
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      Rails.logger.debug "Exception occurred #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = "ALTER TABLE ticket_archived_data
                          DROP INDEX index_account_id_category_and_created_at,
                          DROP INDEX index_ticket_archived_data_on_account_id_and_display_id,
                          DROP INDEX index_account_id_group_id_and_created_at,
                          DROP INDEX index_account_id_requester_id_and_updated_at,
                          DROP INDEX index_account_id_responder_id_status_and_created_at,
                          DROP INDEX index_account_id_department_id_and_created_at,
                          ADD INDEX index_category_and_account_id_created_at(category, account_id, created_at),
                          ADD UNIQUE INDEX index_ticket_archived_data_on_account_id_and_display_id(display_id, account_id),
                          ADD INDEX index_group_id_and_account_id_created_at(group_id, account_id, created_at),
                          ADD INDEX index_requester_id_and_account_id_updated_at(requester_id, account_id, updated_at),
                          ADD INDEX index_account_id_and_responder_id_and_status_created_at(responder_id, account_id, created_at, status),
                          ADD INDEX index_department_id_account_id_created_at(department_id_value, account_id, created_at);"
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      Rails.logger.debug "Exception occurred #{e.message}"
    end
  end
end
