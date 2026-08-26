# frozen_string_literal: true
class CreateAiAgents < ActiveRecord::Migration[7.0]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `ai_agents` (
      `id` bigint(20) NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `agent_id` bigint(20) NOT NULL,
      `name` varchar(255) NOT NULL,
      `status` tinyint(3) unsigned DEFAULT 1,
      `usage_state` tinyint(3) unsigned DEFAULT 1,
      `agent_type` tinyint(3) unsigned DEFAULT 1,
      `additional_properties` json DEFAULT NULL,
      `created_by` bigint(20) DEFAULT NULL,
      `updated_by` bigint(20) DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_ai_agents_on_account_id_agent_id` (`account_id`, `agent_id`),
      KEY `index_ai_agents_on_account_id_status` (`account_id`, `status`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"

    MigrationTemplates.execute!('alter_table', { sql: create_table_sql })
  end

  def self.down
    alter_table_sql = 'DROP TABLE ai_agents;'
    MigrationTemplates.execute!('alter_table', { sql: alter_table_sql })
  end
end
