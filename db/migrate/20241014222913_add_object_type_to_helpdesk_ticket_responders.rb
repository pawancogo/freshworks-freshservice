class AddObjectTypeToHelpdeskTicketResponders < ActiveRecord::Migration[6.1]
  shard :none
  def up
    alter_table_sql = 'ALTER TABLE helpdesk_ticket_responders add column object_type integer default 1;'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end

  def down
    alter_table_sql = 'ALTER TABLE helpdesk_ticket_responders drop column object_type;'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
