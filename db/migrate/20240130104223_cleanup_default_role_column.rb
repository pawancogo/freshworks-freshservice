class CleanupDefaultRoleColumn < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE roles DROP COLUMN default_role;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE roles ADD COLUMN default_role boolean default false;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
