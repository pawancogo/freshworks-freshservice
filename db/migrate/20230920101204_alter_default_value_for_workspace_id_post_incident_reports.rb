# frozen_string_literal: true

class AlterDefaultValueForWorkspaceIdPostIncidentReports < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE post_incident_reports CHANGE COLUMN workspace_id workspace_id BIGINT(20) unsigned NOT NULL;'
    MigrationTemplates.execute!('alter_table', { sql: alter_table_sql })
  end

  def self.down
    alter_table_sql = 'ALTER TABLE post_incident_reports CHANGE COLUMN workspace_id workspace_id BIGINT(20) unsigned DEFAULT 2;'
    MigrationTemplates.execute!('alter_table', { sql: alter_table_sql })
  end
end
