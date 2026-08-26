# frozen_string_literal: true

class IncreaseUniqueIndexPrefixLengthOnSchemaLessTicketsAndTicketArchivedData < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_schema_less_sql = 'ALTER TABLE helpdesk_schema_less_tickets
                 DROP INDEX index_helpdesk_schema_less_tickets_on_ticket_id_and_string_01,
                 ADD UNIQUE INDEX index_helpdesk_schema_less_tickets_on_ticket_id_and_string_01 (string_tc01(15), account_id)'
    MigrationTemplates.execute!('alter_table', sql: alter_schema_less_sql)

    alter_archived_sql = 'ALTER TABLE ticket_archived_data
                 DROP INDEX index_ticket_archived_data_on_access_token_and_account_id,
                 ADD UNIQUE INDEX index_ticket_archived_data_on_access_token_and_account_id (access_token(15), account_id)'
    MigrationTemplates.execute!('alter_table', sql: alter_archived_sql)
  end

  def self.down
    alter_schema_less_sql = 'ALTER TABLE helpdesk_schema_less_tickets
                 DROP INDEX index_helpdesk_schema_less_tickets_on_ticket_id_and_string_01,
                 ADD UNIQUE INDEX index_helpdesk_schema_less_tickets_on_ticket_id_and_string_01 (string_tc01(10), account_id)'
    MigrationTemplates.execute!('alter_table', sql: alter_schema_less_sql)

    alter_archived_sql = 'ALTER TABLE ticket_archived_data
                 DROP INDEX index_ticket_archived_data_on_access_token_and_account_id,
                 ADD UNIQUE INDEX index_ticket_archived_data_on_access_token_and_account_id (access_token(10), account_id)'
    MigrationTemplates.execute!('alter_table', sql: alter_archived_sql)
  end
end
