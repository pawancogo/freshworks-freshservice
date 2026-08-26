class AddStateColumnInHelpdeskTicketFieldsAndHelpdeskNestedTicketFields < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE helpdesk_ticket_fields ADD COLUMN state tinyint(2) DEFAULT 1;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    alter_table_sql = "ALTER TABLE helpdesk_nested_ticket_fields ADD COLUMN state tinyint(2) DEFAULT 1;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE helpdesk_ticket_fields DROP COLUMN state;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    alter_table_sql = "ALTER TABLE helpdesk_nested_ticket_fields DROP COLUMN state;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
