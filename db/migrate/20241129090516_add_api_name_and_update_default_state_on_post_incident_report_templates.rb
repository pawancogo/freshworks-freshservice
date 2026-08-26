class AddApiNameAndUpdateDefaultStateOnPostIncidentReportTemplates < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    alter_column_sql = "ALTER TABLE post_incident_report_templates ADD COLUMN api_name VARCHAR(255), ALTER COLUMN `state` SET DEFAULT 0;"
    MigrationTemplates.execute!("alter_table", sql: alter_column_sql)
  end

  def self.down
    alter_column_sql = "ALTER TABLE post_incident_report_templates DROP COLUMN api_name, ALTER COLUMN `state` SET DEFAULT 1;"
    MigrationTemplates.execute!("alter_table", sql: alter_column_sql)
  end
end
