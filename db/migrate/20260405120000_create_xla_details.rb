# frozen_string_literal: true

class CreateXlaDetails < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = <<~SQL
      CREATE TABLE `xla_details` (
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `account_id` bigint(20) NOT NULL,
        `xla_entity_type` varchar(255) NOT NULL,
        `xla_entity_id` bigint(20) unsigned NOT NULL,
        `xla_policy_id` bigint(20) DEFAULT NULL,
        `reliability_score` tinyint(4) DEFAULT NULL,
        `effort_score` tinyint(4) DEFAULT NULL,
        `quality_score` tinyint(4) DEFAULT NULL,
        `xla_score` tinyint(4) DEFAULT NULL,
        `reliability_score_level` tinyint(4) DEFAULT NULL,
        `effort_score_level` tinyint(4) DEFAULT NULL,
        `quality_score_level` tinyint(4) DEFAULT NULL,
        `xla_score_level` tinyint(4) DEFAULT NULL,
        `xla_recal_due_by` datetime DEFAULT NULL,
        `xla_escalated` boolean DEFAULT false,
        `xla_escalation_level` tinyint(4) DEFAULT NULL,
        `meta` json DEFAULT NULL,
        `created_at` datetime NOT NULL,
        `updated_at` datetime NOT NULL,
        PRIMARY KEY (`id`, `account_id`),
        UNIQUE INDEX `index_xla_details_on_account_id_xla_entity` (`account_id`, `xla_entity_type`, `xla_entity_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_unicode_ci
        PARTITION BY HASH(account_id) PARTITIONS 128;
    SQL
    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'xla_details' })
  end

  def self.down
    drop_table_sql = 'DROP TABLE xla_details;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
