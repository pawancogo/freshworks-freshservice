class AddIndexToHelpdeskResponders < ActiveRecord::Migration[6.1]
  shard :none

  def up
    alter_table_sql = 'create unique index index_on_account_id_ticket_id_object_id_and_object_type
    on helpdesk_ticket_responders (account_id, ticket_id, object_id, object_type);'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end

  def down
    alter_table_sql = 'drop index index_on_account_id_ticket_id_object_id_and_object_type on helpdesk_ticket_responders;'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
