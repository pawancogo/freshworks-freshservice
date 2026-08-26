class AddApiNameToBusinessCalendarPolicies < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE business_calendar_policies add column api_name  varchar(255),
                                                         add column created_by bigint(20),
                                                         add column updated_by bigint(20),
                                                         add unique index index_business_calendar_policies_on_accid_ws_apiname (account_id, workspace_id, api_name);"
     MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
     alter_table_sql = "ALTER TABLE business_calendar_policies drop column api_name,
                                          drop column created_by,
                                          drop column updated_by,
                                          drop index index_business_calendar_policies_on_accid_ws_apiname;"
     MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
