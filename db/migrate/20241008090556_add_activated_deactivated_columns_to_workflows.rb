class AddActivatedDeactivatedColumnsToWorkflows < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = <<-SQL
      ALTER TABLE workflows
      ADD COLUMN activated_at DATETIME DEFAULT NULL,
      ADD COLUMN deactivated_at DATETIME DEFAULT NULL,
      ADD COLUMN activated_by BIGINT DEFAULT NULL,
      ADD COLUMN deactivated_by BIGINT DEFAULT NULL;
    SQL
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = <<-SQL
      ALTER TABLE workflows 
      DROP COLUMN activated_at,
      DROP COLUMN deactivated_at,
      DROP COLUMN activated_by,
      DROP COLUMN deactivated_by;
    SQL
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
