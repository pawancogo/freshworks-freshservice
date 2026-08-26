class AddMetaColumnToDataExports < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE data_exports ADD COLUMN meta text;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE data_exports DROP COLUMN meta;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
