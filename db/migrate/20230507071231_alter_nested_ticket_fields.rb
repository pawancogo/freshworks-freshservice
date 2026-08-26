class AlterNestedTicketFields < ActiveRecord::Migration[5.2]
  shard :none

  def self.up    
    alter_table_sql = "ALTER TABLE helpdesk_nested_ticket_fields MODIFY COLUMN workspace_id int(11) DEFAULT 2, DROP INDEX index_helpdesk_nested_ticket_fields_on_account_id_and_name, ADD UNIQUE KEY index_helpdesk_nested_tf_on_acc_id_and_ws_and_name (account_id, workspace_id, name);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE helpdesk_nested_ticket_fields MODIFY COLUMN workspace_id int(11) DEFAULT NULL, DROP INDEX index_helpdesk_nested_tf_on_acc_id_and_ws_and_name, ADD UNIQUE KEY index_helpdesk_nested_ticket_fields_on_account_id_and_name (account_id, name);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
