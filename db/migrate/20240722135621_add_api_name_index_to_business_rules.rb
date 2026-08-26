class AddApiNameIndexToBusinessRules < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE business_rules
    DROP INDEX index_business_rules_on_accid_apiname,
    ADD INDEX index_business_rules_on_accid_wsid_mod_apiname (`account_id`, `workspace_id`, `module_type`, `api_name`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE business_rules
    DROP INDEX index_business_rules_on_accid_wsid_mod_apiname,
    ADD INDEX index_business_rules_on_accid_apiname (`account_id`, `workspace_id`, `api_name`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
