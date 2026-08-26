class AddColumnsToPostIncidentReportTemplates < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE post_incident_report_templates ADD COLUMN created_by BIGINT(20), ADD COLUMN updated_by BIGINT(20), ADD COLUMN `primary` TINYINT(2) UNSIGNED DEFAULT 0,
                      ADD COLUMN `deleted` TINYINT(2) UNSIGNED DEFAULT 0, ADD COLUMN is_related_incident_enabled TINYINT(2) UNSIGNED DEFAULT 0;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE post_incident_report_templates DROP COLUMN created_by, DROP COLUMN updated_by, DROP COLUMN `primary`, DROP COLUMN `deleted`, DROP COLUMN is_related_incident_enabled;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
