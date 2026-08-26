class AlterDefaultWorkspaceIdFromHelpdeskTicketFields < ActiveRecord::Migration[5.2]
  shard :none

  def self.up    
    alter_table_sql = "ALTER TABLE helpdesk_ticket_fields MODIFY COLUMN workspace_id int(11) DEFAULT 2;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE helpdesk_ticket_fields MODIFY COLUMN workspace_id int(11) DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
