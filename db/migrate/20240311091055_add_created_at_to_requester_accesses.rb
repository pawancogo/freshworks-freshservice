class AddCreatedAtToRequesterAccesses < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE requester_accesses add column created_at datetime DEFAULT CURRENT_TIMESTAMP;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE requester_accesses drop column created_at;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
