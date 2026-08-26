# frozen_string_literal: true
class CreateAiAgentChannelMappings < ActiveRecord::Migration[7.0]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `ai_agent_channel_mappings` (
      `id` bigint(20) NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `ai_agent_id` bigint(20) NOT NULL,
      `channel` tinyint(3) unsigned NOT NULL,
      `channel_instance_id` varchar(255) NOT NULL,
      `status` tinyint(3) DEFAULT 0 NOT NULL,
      `additional_settings` json DEFAULT NULL,
      `launched_channels` json DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `idx_ai_agent_channel_mappings_agent_channel_instance` (`account_id`, `ai_agent_id`, `channel`, `channel_instance_id`),
      KEY `idx_ai_agent_channel_mappings_account_channel` (`account_id`, `channel`),
      KEY `idx_ai_agent_channel_mappings_account_ai_agent` (`account_id`, `ai_agent_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"

    MigrationTemplates.execute!('alter_table', { sql: create_table_sql })

  end

  def self.down
    alter_table_sql = 'DROP TABLE ai_agent_channel_mappings;'
    MigrationTemplates.execute!('alter_table', { sql: alter_table_sql })
  end
end
