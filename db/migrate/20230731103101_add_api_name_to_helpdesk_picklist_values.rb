class AddApiNameToHelpdeskPicklistValues < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE helpdesk_picklist_values add column api_name varchar(512),
                                              add column created_by bigint(20),
                                              add column updated_by bigint(20),
                                              add unique index index_accid_ptype_pid_apiname (account_id, pickable_type, pickable_id, api_name);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE helpdesk_picklist_values drop column api_name,
                                               drop column created_by,
                                               drop column updated_by,
                                               drop index index_accid_ptype_pid_apiname;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
