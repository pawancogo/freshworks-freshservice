class AddDeletedColumnToWorkflows < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE workflows
      ADD COLUMN deleted boolean DEFAULT false"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE workflows 
      DROP COLUMN deleted"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

end
