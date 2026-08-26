class AddPlannedToReleases < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql_add_columns = "ALTER TABLE itil_releases
    ADD COLUMN planned boolean DEFAULT false"

    MigrationTemplates.execute!("alter_table", sql: sql_add_columns)
  end

  def self.down
    sql_delete_columns = "ALTER TABLE itil_releases
    DROP COLUMN planned"
  
    MigrationTemplates.execute!("alter_table", sql: sql_delete_columns)
  end
end
