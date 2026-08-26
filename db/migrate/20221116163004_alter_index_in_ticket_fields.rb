class AlterIndexInTicketFields < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE helpdesk_ticket_fields ADD UNIQUE KEY `index_helpdesk_ticket_fields_on_account_id_and_name_ws` (`account_id`, `name`, `workspace_id`), DROP INDEX `index_helpdesk_ticket_fields_on_account_id_and_name`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE helpdesk_ticket_fields DROP INDEX `index_helpdesk_ticket_fields_on_account_id_and_name_ws`, ADD UNIQUE KEY `index_helpdesk_ticket_fields_on_account_id_and_name` (`account_id`, `name`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
