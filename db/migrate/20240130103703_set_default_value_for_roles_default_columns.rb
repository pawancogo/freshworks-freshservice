class SetDefaultValueForRolesDefaultColumns < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE roles MODIFY COLUMN `default` boolean DEFAULT false;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE roles MODIFY COLUMN `default` boolean;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
