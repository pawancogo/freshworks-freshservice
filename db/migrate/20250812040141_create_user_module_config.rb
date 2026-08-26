class CreateUserModuleConfig < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `user_module_load_configs` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `user_id` bigint(20) NOT NULL,
      `load_limit` int(11) NOT NULL,
      `module_name` int(11) NOT NULL,
      `last_assigned_at` datetime DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`, `account_id`),
      UNIQUE KEY `index_account_id_user_id_module_name` (`account_id`, `user_id`, `module_name`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    PARTITION BY HASH(account_id) PARTITIONS 128;"
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'user_module_load_configs'
    })
  end

  def self.down
    drop_table_sql = 'DROP TABLE user_module_load_configs'
    MigrationTemplates.execute!('alter_table', {
      sql: drop_table_sql })
  end
end
