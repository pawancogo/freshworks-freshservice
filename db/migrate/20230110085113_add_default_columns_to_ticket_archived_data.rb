class AddDefaultColumnsToTicketArchivedData < ActiveRecord::Migration[5.2]

  shard :none

  def self.up
    begin
    alter_table_sql = "ALTER TABLE ticket_archived_data
                        ADD COLUMN requester_id bigint(20),
                        ADD COLUMN responder_id bigint(20),
                        ADD COLUMN status bigint(20),
                        ADD COLUMN source INT(11),
                        ADD COLUMN subject VARCHAR(255),
                        ADD COLUMN display_id bigint(20),
                        ADD COLUMN owner_id bigint(20),
                        ADD COLUMN group_id bigint(20),
                        ADD COLUMN due_by DATETIME,
                        ADD COLUMN frDueBy DATETIME,
                        ADD COLUMN isescalated TINYINT(1),
                        ADD COLUMN priority bigint(20),
                        ADD COLUMN fr_escalated TINYINT(1),
                        ADD COLUMN ticket_type VARCHAR(255),
                        ADD COLUMN urgency SMALLINT(6),
                        ADD COLUMN impact SMALLINT(6),
                        ADD COLUMN department_id_value bigint(20),
                        ADD COLUMN category VARCHAR(255),
                        ADD COLUMN sub_category VARCHAR(255),
                        ADD COLUMN item_category VARCHAR(255),
                        ADD COLUMN access_token VARCHAR(255),
                        ADD COLUMN archived_at DATETIME,
                        MODIFY COLUMN meta_data mediumtext,
                        ADD INDEX index_account_id_and_created_at_and_id(account_id, created_at, id),
                        ADD INDEX index_account_id_and_due_by_and_id(account_id, due_by, id),
                        ADD INDEX index_category_and_account_id_created_at(category, account_id, created_at),
                        ADD UNIQUE INDEX index_ticket_archived_data_on_account_id_and_display_id(display_id, account_id),
                        ADD INDEX index_group_id_and_account_id_created_at(group_id, account_id, created_at),
                        ADD INDEX index_requester_id_and_account_id_updated_at(requester_id, account_id, updated_at),
                        ADD INDEX index_account_id_and_responder_id_and_status_created_at(responder_id, account_id, created_at, status),
                        ADD INDEX index_status_account_id_created(account_id, status, created_at),
                        ADD INDEX index_department_id_account_id_created_at(department_id_value, account_id, created_at);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    alter_table_sql = "ALTER TABLE ticket_archived_data DROP COLUMN ticket_display_id"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      Rails.logger.info "Exception in adding default fields to ticket_archived_data: #{e.message}"
    end
  end

  def self.down
    begin
    alter_table_sql = "ALTER TABLE ticket_archived_data 
                        DROP COLUMN requester_id,
                        DROP COLUMN responder_id,
                        DROP COLUMN status,
                        DROP COLUMN source,
                        DROP COLUMN subject,
                        DROP COLUMN display_id,
                        DROP COLUMN owner_id,
                        DROP COLUMN group_id,
                        DROP COLUMN due_by,
                        DROP COLUMN frDueBy,
                        DROP COLUMN isescalated,
                        DROP COLUMN priority,
                        DROP COLUMN fr_escalated,
                        DROP COLUMN ticket_type,
                        DROP COLUMN urgency,
                        DROP COLUMN impact,
                        DROP COLUMN department_id_value,
                        DROP COLUMN category,
                        DROP COLUMN sub_category,
                        DROP COLUMN item_category,
                        DROP COLUMN access_token,
                        DROP COLUMN archived_at,
                        MODIFY COLUMN meta_data text,
                        DROP INDEX index_account_id_and_created_at_and_id,
                        DROP INDEX index_account_id_and_due_by_and_id,
                        DROP INDEX index_category_and_account_id_created_at,
                        DROP INDEX index_ticket_archived_data_on_account_id_and_display_id,
                        DROP INDEX index_group_id_and_account_id_created_at,
                        DROP INDEX index_requester_id_and_account_id_updated_at,
                        DROP INDEX index_account_id_and_responder_id_and_status_created_at,
                        DROP INDEX index_status_account_id_created,
                        DROP INDEX index_department_id_account_id_created_at;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    alter_table_sql = "ALTER TABLE ticket_archived_data ADD COLUMN ticket_display_id bigint(20) NOT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      Rails.logger.info "Exception in adding default fields to ticket_archived_data: #{e.message}"
    end
  end
end
