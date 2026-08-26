class AddPostIncidentReportTemplatesIdToPostIncidentReports < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE post_incident_reports ADD COLUMN post_incident_report_template_id bigint(20), ADD UNIQUE INDEX index_post_incident_reports_on_template_id (account_id, ticket_id, workspace_id, post_incident_report_template_id);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE post_incident_reports DROP COLUMN post_incident_report_template_id, DROP INDEX index_post_incident_reports_on_template_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
