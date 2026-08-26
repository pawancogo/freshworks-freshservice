class AddOptionsToDataExport < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE data_exports ADD options json DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE data_exports drop options;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
