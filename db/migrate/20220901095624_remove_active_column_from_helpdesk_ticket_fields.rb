class RemoveActiveColumnFromHelpdeskTicketFields < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE helpdesk_ticket_fields DROP COLUMN active;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE helpdesk_ticket_fields ADD COLUMN active tinyint(1) DEFAULT 1;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
