class AddWorkspaceToTicketfield < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
  	alter_table_sql = "ALTER TABLE helpdesk_ticket_fields ADD COLUMN workspace_id int(11);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
  	alter_table_sql = "ALTER TABLE helpdesk_ticket_fields DROP COLUMN workspace_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
