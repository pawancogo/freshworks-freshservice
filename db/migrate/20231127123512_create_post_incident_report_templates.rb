# frozen_string_literal: true

class CreatePostIncidentReportTemplates < ActiveRecord::Migration[5.2]

  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `post_incident_report_templates` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `name` varchar(255) NOT NULL,
      `template_data` mediumtext NOT NULL,
      `state` tinyint unsigned DEFAULT 1,
      `workspace_id` int(11) DEFAULT 2 NOT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_post_incident_report_templates_on_acc_id_workspace_id_name` (`account_id`,`workspace_id`, `name`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;"
    MigrationTemplates.execute!("create_table", { sql: create_table_sql, table_name: "post_incident_report_templates" })
  end

  def self.down
    alter_table_sql = "DROP TABLE post_incident_report_templates;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
