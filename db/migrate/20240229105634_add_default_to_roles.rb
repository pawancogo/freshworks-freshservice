class AddDefaultToRoles < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE roles ADD COLUMN `default` boolean;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    # Sync values for existing records.
    update_sql = "UPDATE roles SET `default` = default_role;"
    MigrationTemplates.execute!("alter_table", sql: update_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE roles DROP COLUMN `default`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
