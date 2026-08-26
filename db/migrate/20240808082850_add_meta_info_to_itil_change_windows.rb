class AddMetaInfoToItilChangeWindows < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_change_windows ADD COLUMN meta_info json DEFAULT NULL;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_change_windows DROP COLUMN meta_info"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
