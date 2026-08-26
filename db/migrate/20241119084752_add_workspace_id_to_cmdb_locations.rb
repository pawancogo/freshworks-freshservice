class AddWorkspaceIdToCmdbLocations < ActiveRecord::Migration[6.1]
  # Necessary index to be added for workspace_id column. Need to verify performance impact on ESM as well
  shard :none

  def self.up
    sql = "ALTER TABLE cmdb_locations
           add column workspace_id int(11);"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = "ALTER TABLE cmdb_locations
           drop column workspace_id;"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
