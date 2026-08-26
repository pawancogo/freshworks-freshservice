class AddApprovalStatusUpdatedAtToItilChangeStates < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_change_states ADD approval_status_updated_at datetime;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_change_states drop approval_status_updated_at;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
