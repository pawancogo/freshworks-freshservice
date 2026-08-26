class AddPositionToWorkspaces < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql = "ALTER TABLE workspaces ADD COLUMN position INTEGER NOT NULL DEFAULT 0;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      puts "Error adding column position in workspaces: #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = "ALTER TABLE workspaces DROP COLUMN position;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      puts "Error while dropping column position in workspaces: #{e.message}"
    end
  end
end
