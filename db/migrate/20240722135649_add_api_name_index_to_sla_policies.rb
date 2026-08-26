class AddApiNameIndexToSlaPolicies < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE sla_policies
    DROP INDEX index_sla_policies_on_accid_apiname,
    ADD INDEX index_sla_policies_on_pt_accid_apiname (`account_id`, `workspace_id`, `policy_type`, `parent_entity`, `api_name`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE sla_policies
    DROP INDEX index_sla_policies_on_pt_accid_apiname,
    ADD INDEX index_sla_policies_on_accid_apiname (`account_id`, `workspace_id`, `api_name`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
