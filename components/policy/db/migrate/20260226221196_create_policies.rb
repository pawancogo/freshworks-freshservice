# frozen_string_literal: true
class CreatePolicies < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = <<~SQL
      CREATE TABLE `policies` (
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `name` varchar(255) NOT NULL,
        `description` text,
        `account_id` bigint(20) NOT NULL,
        `position` int,
        `active` boolean DEFAULT true,
        `deleted` boolean DEFAULT false,
        `workspace_id` int NOT NULL,
        `created_by` bigint(20),
        `updated_by` bigint(20),
        `api_name` varchar(255),
        `policy_type` int NOT NULL,
        `module_type` int NOT NULL,
        `is_default` tinyint NOT NULL DEFAULT 0,
        `status` int NOT NULL,
        `published_policy_id` bigint(20),
        `created_at` datetime NOT NULL,
        `updated_at` datetime NOT NULL,
        PRIMARY KEY (`id`, `account_id`),
        UNIQUE INDEX `index_policies_on_acc_ws_mod_pol_status_name` (`account_id`, `workspace_id`, `module_type`, `policy_type`, `status`, `name`, `deleted`),
        UNIQUE INDEX `index_policies_on_acc_ws_mod_pol_api_name` (`account_id`, `workspace_id`, `module_type`, `policy_type`, `api_name`),
        INDEX `index_policies_on_acc_ws_mod_pol_status_position` (`account_id`, `workspace_id`, `module_type`, `policy_type`, `status`, `position`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        PARTITION BY HASH(account_id) PARTITIONS 128;
    SQL

    MigrationTemplates.execute!('create_table', sql: create_table_sql, table_name: 'policies')

  end

  def self.down
    alter_table_sql = 'DROP TABLE policies;'
    MigrationTemplates.execute!('alter_table', { sql: alter_table_sql })
  end
end
