class AddPublishDetailsToWorkspace < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql = "ALTER TABLE workspaces add column published_at datetime,
                                              add column published_by bigint(20);"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue e
      puts "Exception Occurred While Adding published_at and published_by Column In workspaces #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = "ALTER TABLE workspaces drop column published_at,
                                              drop column published_by;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue e
      puts "Exception Occurred While dropping published_at and published_by Column In workspaces #{e.message}"
    end
  end
end
