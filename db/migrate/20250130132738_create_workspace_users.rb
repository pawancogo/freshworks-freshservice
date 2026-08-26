class CreateWorkspaceUsers < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = 'CREATE TABLE `workspace_users` (
                `id` bigint(20) NOT NULL AUTO_INCREMENT,
                `account_id` bigint(20) NOT NULL,
                `workspace_id` int(11) NOT NULL,
                `user_id` bigint(20) NOT NULL,
                `created_at` datetime DEFAULT NULL,
                `updated_at` datetime DEFAULT NULL,
                PRIMARY KEY (`id`, `account_id`),
                UNIQUE KEY `index_workspace_users_on_account_id_ws_id_user_id` (`account_id`, `workspace_id`, `user_id`)
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
                PARTITION BY HASH(account_id) PARTITIONS 128;'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'DROP TABLE workspace_users'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
