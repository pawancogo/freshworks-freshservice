class AddPlannedFieldsToTasks < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE itil_tasks ADD COLUMN planned_start_date datetime DEFAULT NULL, ADD COLUMN planned_end_date datetime DEFAULT NULL, ADD COLUMN planned_effort INTEGER(11) DEFAULT NULL, ADD COLUMN planned boolean DEFAULT 0;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE itil_tasks DROP COLUMN planned_start_date, DROP COLUMN planned_end_date, DROP COLUMN planned_effort, DROP COLUMN planned;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
