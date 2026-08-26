class AddServiceIdUniqueIndexInItilApprovals < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE itil_approvals ADD UNIQUE INDEX index_account_id_service_id_approvable_id_approvable_type (account_id, service_id, approvable_id, approvable_type);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_approvals DROP INDEX index_account_id_service_id_approvable_id_approvable_type;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
