class SeedRelatedIncidentToPostIncidentReports < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE post_incident_reports ADD COLUMN is_related_incident_enabled TINYINT(2) UNSIGNED DEFAULT 0;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE post_incident_reports DROP COLUMN is_related_incident_enabled;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
