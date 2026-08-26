# frozen_string_literal: true

class CreatePostIncidentReports < ActiveRecord::Migration[5.2]

  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `post_incident_reports` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) unsigned NOT NULL,
      `ticket_id` bigint(20) unsigned NOT NULL,
      `display_id` bigint(20) unsigned NOT NULL,
      `updated_by` bigint(20) unsigned NOT NULL,
      `subject` varchar(255) NOT NULL,
      `state` tinyint unsigned DEFAULT 1,
      `workspace_id` bigint(20) unsigned DEFAULT 2,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_post_incident_report_on_acc_id_ticket_id` (`account_id`,`ticket_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", { sql: create_table_sql, table_name: "post_incident_reports" })
  end

  def self.down
    alter_table_sql = "DROP TABLE post_incident_reports;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
