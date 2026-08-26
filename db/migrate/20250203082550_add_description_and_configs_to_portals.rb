class AddDescriptionAndConfigsToPortals < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql_add_columns = "ALTER TABLE portals ADD COLUMN description text DEFAULT NULL, ADD COLUMN configs json DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: sql_add_columns)
  end

  def self.down
    sql_remove_columns = "ALTER TABLE portals DROP COLUMN description, DROP COLUMN configs;"
    MigrationTemplates.execute!("alter_table", sql: sql_remove_columns)
  end
end
