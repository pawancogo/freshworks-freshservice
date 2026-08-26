class AddWorkspaceIdToDepartments < ActiveRecord::Migration[6.1]

# necessary index to be added for workspace_id column. Need to verify performance impact on ESM as well
shard :none  
  def self.up
    sql = "ALTER TABLE itil_departments
           add column workspace_id integer(11);"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = "ALTER TABLE itil_departments
           drop column workspace_id;"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
