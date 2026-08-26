class AddApiNameToHelpdeskTicketFields < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE helpdesk_ticket_fields add column api_name  varchar(255),
                                              add column created_by bigint(20),
                                              add column updated_by bigint(20),
                                              add unique index index_helpdesk_ticket_fields_on_account_id_api_name_ws (account_id, api_name, workspace_id);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE helpdesk_ticket_fields drop column api_name,
                                               drop column created_by,
                                               drop column updated_by,
                                               drop index index_helpdesk_ticket_fields_on_account_id_api_name_ws;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
