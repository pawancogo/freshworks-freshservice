class AddTriggeredAtColumnToItilApprovals < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_approvals ADD COLUMN triggered_at datetime default null"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_approvals DROP COLUMN triggered_at"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
