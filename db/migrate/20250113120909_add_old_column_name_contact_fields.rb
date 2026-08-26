class AddOldColumnNameContactFields < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql_add_columns = "ALTER TABLE contact_fields ADD COLUMN old_column_name varchar(255) DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: sql_add_columns)
  end

  def self.down
    sql_add_columns = "ALTER TABLE contact_fields DROP COLUMN old_column_name"
    MigrationTemplates.execute!("alter_table", sql: sql_add_columns)
  end
end
