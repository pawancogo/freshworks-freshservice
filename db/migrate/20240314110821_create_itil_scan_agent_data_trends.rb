# frozen_string_literal: true
class CreateItilScanAgentDataTrends < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `itil_scan_agent_data_trends` (
    `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
    `account_id` bigint(20) NOT NULL,
    `scan_agent_id` bigint(20) NOT NULL,
    `last_error` text(1024) DEFAULT NULL,
    `version` varchar(255) NOT NULL,
    `crash_error` text(1024) DEFAULT NULL,
    `crash_count` int(11) NOT NULL DEFAULT 0,
    `created_at` datetime,
    `updated_at` datetime,
    PRIMARY KEY (`id`, `account_id`),
    UNIQUE KEY `index_on_account_id_scan_agent_id_version` (`account_id`, `scan_agent_id`, `version`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
    PARTITION BY HASH(account_id) PARTITIONS 128;"
    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'itil_scan_agent_data_trends' })
  end

  def self.down
    drop_table_sql = 'DROP TABLE itil_scan_agent_data_trends;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
