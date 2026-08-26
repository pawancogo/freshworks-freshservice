class CreateUserPortalMappings < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = 'CREATE TABLE `user_portal_mappings` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `user_id` bigint(20) NOT NULL,
      `portal_ids` json DEFAULT NULL,
      `portal_versions` json DEFAULT NULL,
      `created_at` datetime NOT NULL,
      `updated_at` datetime(3) NOT NULL,
      PRIMARY KEY (`id`, `account_id`),
      UNIQUE KEY `index_user_portal_mappings_on_acc_id_user_id` (`account_id`, `user_id`),
      KEY `index_user_portal_mappings_on_account_id_portal_ids_mvi` (`account_id`, (CAST(`portal_ids` AS UNSIGNED ARRAY)))
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    PARTITION BY HASH(account_id) PARTITIONS 128;'
    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'user_portal_mappings' })
  end

  def self.down
    drop_table_sql = 'DROP TABLE user_portal_mappings;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end

