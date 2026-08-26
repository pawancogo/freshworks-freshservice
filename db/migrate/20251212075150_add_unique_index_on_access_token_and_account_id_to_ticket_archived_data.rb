class AddUniqueIndexOnAccessTokenAndAccountIdToTicketArchivedData < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_sql = 'ALTER TABLE ticket_archived_data 
                 ADD UNIQUE INDEX index_ticket_archived_data_on_access_token_and_account_id (access_token(10), account_id)'
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end

  def self.down
    alter_sql = 'ALTER TABLE ticket_archived_data 
                 DROP INDEX index_ticket_archived_data_on_access_token_and_account_id'
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end
end
