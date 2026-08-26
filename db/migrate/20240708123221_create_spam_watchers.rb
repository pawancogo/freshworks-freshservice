class CreateSpamWatchers < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    create_table_sql = "CREATE TABLE `spam_watchers` (
      `id` bigint(20) NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `user_id` bigint(20) NOT NULL,
      `user_type` varchar(255) NOT NULL,
      `spam_watcher_model` varchar(255) NOT NULL,
      `type` varchar(255) NOT NULL,
      `spam_activity` MEDIUMTEXT NOT NULL,
      `blocked_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`, `account_id`)
      )"
      MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'spam_watchers' })
  end

  def self.down
    alter_table_sql = 'DROP TABLE spam_watchers;'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
