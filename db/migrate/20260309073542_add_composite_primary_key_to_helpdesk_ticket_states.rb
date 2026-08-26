class AddCompositePrimaryKeyToHelpdeskTicketStates < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE helpdesk_ticket_states ADD PRIMARY KEY (account_id, id)'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE helpdesk_ticket_states DROP PRIMARY KEY'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
