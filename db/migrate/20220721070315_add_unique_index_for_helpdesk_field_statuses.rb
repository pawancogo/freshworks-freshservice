class AddUniqueIndexForHelpdeskFieldStatuses < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql = "ALTER TABLE helpdesk_ticket_statuses ADD UNIQUE INDEX index_helpdesk_ticket_statuses_on_account_id_and_name (account_id, name);"
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      puts "Exception occurred #{e.message}"
    end
  end

  def self.down
    begin
      alter_query = 'ALTER TABLE helpdesk_ticket_statuses DROP INDEX index_helpdesk_ticket_statuses_on_account_id_and_name;'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      puts "Exception occurred #{e.message}"
    end
  end

end
