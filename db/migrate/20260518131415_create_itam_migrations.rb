# frozen_string_literal: true
class CreateItamMigrations < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `itam_migrations` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `batch_id` char(36) NOT NULL,
      `account_id` bigint(20) NOT NULL,
      `migration_type` tinyint(4) NOT NULL,
      `status` tinyint(4) NOT NULL DEFAULT 0,
      `started_at` datetime DEFAULT NULL,
      `completed_at` datetime DEFAULT NULL,
      `error_info` json DEFAULT NULL,
      `request_info` json DEFAULT NULL,
      `snapshot_before` json DEFAULT NULL,
      `snapshot_after` json DEFAULT NULL,
      `created_at` datetime NOT NULL,
      `updated_at` datetime NOT NULL,
      PRIMARY KEY (`id`),
      KEY `index_itam_migrations_on_account_id` (`account_id`),
      KEY `index_itam_migrations_on_batch_id_status` (`batch_id`, `status`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;"

    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'itam_migrations',
      shards: 'global'
    })
  end

  def self.down
    MigrationTemplates.execute!('alter_table', {
      sql: 'DROP TABLE `itam_migrations`'
    })
  end
end
