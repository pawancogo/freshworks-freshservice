# frozen_string_literal: true

class CreateSurveyTriggers < ActiveRecord::Migration[5.2]

  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `survey_triggers` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) unsigned NOT NULL,
      `name` varchar(255) NOT NULL,
      `description` varchar(1000) DEFAULT NULL,
      `trigger_type` tinyint unsigned NOT NULL,
      `active` tinyint unsigned DEFAULT 1,
      `position` integer DEFAULT NULL,
      `workspace_id` int(11) NOT NULL DEFAULT '2',
      `survey_id` varchar(255) NOT NULL,
      `module_id` tinyint unsigned NOT NULL,
      `channels` json DEFAULT NULL,
      `survey_info` json DEFAULT NULL,
      `event` text DEFAULT NULL,
      `config` text DEFAULT NULL,
      `audience` json DEFAULT NULL,
      `api_name` varchar(255) DEFAULT NULL,
      `created_by` bigint(20) unsigned NOT NULL,
      `updated_by` bigint(20) unsigned NOT NULL,
      `created_at` datetime NOT NULL,
      `updated_at` datetime NOT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_survey_triggers_on_account_id_and_name` (`account_id`, `name`),
      KEY `index_survey_triggers_on_account_id_workspace_id` (`account_id`, `workspace_id`),
      KEY `index_survey_triggers_on_account_id_workspace_id_trigger_type` (`account_id`, `workspace_id`, `trigger_type`),
      KEY `index_survey_triggers_on_account_id_workspace_id_survey_id` (`account_id`, `workspace_id`, `survey_id`),
      KEY `index_survey_triggers_on_account_id_workspace_id_name` (`account_id`, `workspace_id`, `name`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;"
    MigrationTemplates.execute!("create_table", { sql: create_table_sql, table_name: "survey_triggers" })
  end

  def self.down
    drop_table_sql = "DROP TABLE `survey_triggers`;"
    MigrationTemplates.execute!("alter_table", { sql: drop_table_sql })
  end
end
