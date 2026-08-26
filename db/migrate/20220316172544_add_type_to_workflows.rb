class AddTypeToWorkflows < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql = 'ALTER TABLE workflows ADD COLUMN workflow_type SMALLINT UNSIGNED DEFAULT NULL'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'ALTER TABLE workflows DROP COLUMN workflow_type'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
