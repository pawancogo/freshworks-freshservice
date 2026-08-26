class CreateRiskProfiles < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = <<~SQL
      CREATE TABLE `risk_profiles` (
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `name` varchar(255) NOT NULL,
        `description` text,
        `account_id` bigint(20) NOT NULL,
        `config` json,
        `score_conditions` json,
        `module_type` tinyint(2) NOT NULL,
        `workspace_id` int(11) NOT NULL,
        `published_risk_profile_id` bigint(20),
        `status` tinyint(2) NOT NULL,
        `deleted` boolean DEFAULT false,
        `api_name` varchar(255) DEFAULT NULL,
        `created_at` datetime DEFAULT NULL,
        `updated_at` datetime DEFAULT NULL,
        PRIMARY KEY (`id`, `account_id`),
        UNIQUE KEY `idx_account_workspace_module_name_status` (`account_id`,`workspace_id`,`module_type`,`name`,`status`),
        UNIQUE KEY `idx_account_workspace_module_apiname` (`account_id`,`workspace_id`,`module_type`,`api_name`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
        PARTITION BY HASH(account_id) PARTITIONS 128;
    SQL

    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'risk_profiles' })
  end

  def self.down
    drop_table_sql = 'DROP TABLE risk_profiles;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
