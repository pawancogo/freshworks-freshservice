class AddAddedByToCmdbRequests < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    # here '0' refers to Cmdb::Request::ADDED_BY[:user]
    query = "ALTER TABLE cmdb_requests ADD COLUMN added_by tinyint(4) DEFAULT 0 NOT NULL"
    MigrationTemplates.execute!("alter_table", sql: query)
  end

  def self.down
    alter_table_sql = "ALTER TABLE cmdb_requests DROP COLUMN added_by"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
