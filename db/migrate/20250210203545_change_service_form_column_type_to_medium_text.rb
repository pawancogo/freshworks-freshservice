class ChangeServiceFormColumnTypeToMediumText < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql_modify_columns = "ALTER TABLE service_forms MODIFY form_data MEDIUMTEXT"
    MigrationTemplates.execute!("alter_table", sql: sql_modify_columns)
  end

  def self.down
    sql_modify_columns = "ALTER TABLE service_forms MODIFY form_data TEXT"
    MigrationTemplates.execute!("alter_table", sql: sql_modify_columns)
  end
end
