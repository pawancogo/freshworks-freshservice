class AddApiNameIndexToBusinessCalendarPolicies < ActiveRecord::Migration[5.2]
   shard :none

  def self.up
    alter_table_sql = "ALTER TABLE business_calendar_policies
    DROP INDEX index_business_calendar_policies_on_accid_ws_apiname,
    ADD INDEX index_business_calendar_policies_on_accid_wsid_mod_apiname (`account_id`, `workspace_id`, `module_type`, `api_name`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE business_calendar_policies
    DROP INDEX index_business_calendar_policies_on_accid_wsid_mod_apiname,
    ADD INDEX index_business_calendar_policies_on_accid_ws_apiname (`account_id`, `workspace_id`, `api_name`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
