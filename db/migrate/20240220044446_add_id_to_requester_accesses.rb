class AddIdToRequesterAccesses < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE requester_accesses add column id bigint(20) NOT NULL AUTO_INCREMENT PRIMARY KEY;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE requester_accesses drop column id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
