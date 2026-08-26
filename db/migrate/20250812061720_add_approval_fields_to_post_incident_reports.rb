# frozen_string_literal: true
class AddApprovalFieldsToPostIncidentReports < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE post_incident_reports
      ADD COLUMN approval_status TINYINT UNSIGNED DEFAULT 4,
      ADD INDEX index_post_incident_reports_on_account_id_and_approval_status (account_id, approval_status);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    Sharding.run_on_all_shards do
      ActiveRecord::Base.connection.execute("insert ignore into schema_migrations values ('20250812061720')")
    end
  end

  def self.down
    # Drop index first
    alter_table_sql = "ALTER TABLE post_incident_reports
      DROP INDEX index_post_incident_reports_on_account_id_and_approval_status,
      DROP COLUMN approval_status;"

    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    Sharding.run_on_all_shards do
      ActiveRecord::Base.connection.execute("delete from schema_migrations where version = '20250812061720'")
    end
  end
end
