# frozen_string_literal: true

class CreateEscalations < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = <<~SQL
      CREATE TABLE `escalations` (
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `policy_id` bigint(20) NOT NULL,
        `escalation_config` json DEFAULT NULL,
        `account_id` bigint(20) NOT NULL,
        `created_at` datetime NOT NULL,
        `updated_at` datetime NOT NULL,
        PRIMARY KEY (`id`, `account_id`),
        UNIQUE INDEX `index_escalations_on_account_id_policy_id` (`account_id`, `policy_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_unicode_ci
        PARTITION BY HASH(account_id) PARTITIONS 128;
    SQL

    MigrationTemplates.execute!('create_table', sql: create_table_sql, table_name: 'escalations')
  end

  def self.down
    MigrationTemplates.execute!('alter_table', { sql: 'DROP TABLE escalations;' })
  end
end
