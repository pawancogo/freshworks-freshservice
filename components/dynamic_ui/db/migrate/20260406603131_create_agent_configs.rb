class CreateAgentConfigs < ActiveRecord::Migration[7.0]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `agent_configs` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `agent_id` bigint(20) NOT NULL,
      `config_id` tinyint unsigned NOT NULL,
      `workspace_id` int(11) DEFAULT NULL,
      `config` json,
      `created_at` datetime NOT NULL,
      `updated_at` datetime NOT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `idx_agent_configs_unique` (`account_id`, `agent_id`, `config_id`, `workspace_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'agent_configs'
    })
  end

  def self.down
    MigrationTemplates.execute!('alter_table', { sql: 'DROP TABLE agent_configs;' })
  end
end
