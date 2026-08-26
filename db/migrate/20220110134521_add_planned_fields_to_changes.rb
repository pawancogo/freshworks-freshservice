class AddPlannedFieldsToChanges < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql_add_columns = "ALTER TABLE itil_changes
     ADD COLUMN planned_effort INTEGER(11)"

     MigrationTemplates.execute!("alter_table", sql: sql_add_columns)
  end

  def self.down
    sql_delete_columns = "ALTER TABLE itil_changes
    DROP COLUMN planned_effort"
    
    MigrationTemplates.execute!("alter_table", sql: sql_delete_columns)
  end
end
