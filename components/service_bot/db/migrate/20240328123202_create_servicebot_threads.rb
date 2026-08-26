# frozen_string_literal: true
class CreateServicebotThreads < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `servicebot_threads` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) unsigned NOT NULL,
      `user_id` bigint(20) unsigned NOT NULL,
      `threadable_id` bigint(20) unsigned NOT NULL,
      `thread_id` varchar(128),
      `threadable_type` varchar(64) NOT NULL,
      `channel` tinyint(3) unsigned NOT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `idx_servicebot_thread_acct_usr_thread` (`account_id`, `user_id`, `threadable_type`, `threadable_id`, `channel`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'servicebot_threads'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE servicebot_threads;'
    MigrationTemplates.execute!('alter_table', { sql: alter_table_sql })
  end
end
