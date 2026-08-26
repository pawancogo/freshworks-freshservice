class UpdatePostIncidentReportTemplatesIndexes < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    drop_uni_index = "ALTER TABLE post_incident_report_templates DROP INDEX index_post_incident_report_templates_on_acc_id_workspace_id_name;"
    MigrationTemplates.execute!("alter_table", sql: drop_uni_index)
  end

  def self.down
    add_uni_index = "ALTER TABLE post_incident_report_templates ADD UNIQUE INDEX index_post_incident_report_templates_on_acc_id_workspace_id_name (account_id, workspace_id, name);"
    MigrationTemplates.execute!("alter_table", sql: add_uni_index)
  end
end
