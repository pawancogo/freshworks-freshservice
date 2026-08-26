class AddServiceIdToItilApprovals < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE itil_approvals ADD COLUMN service_id bigint(20), ADD INDEX index_service_id_accid_id (account_id, service_id, id);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_approvals DROP COLUMN service_id, DROP INDEX index_service_id_accid_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end