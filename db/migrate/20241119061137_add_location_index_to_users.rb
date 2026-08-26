class AddLocationIndexToUsers < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE users ADD INDEX index_users_on_account_id_location_id(account_id, location_id);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE users DROP INDEX index_users_on_account_id_location_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
