# frozen_string_literal: true
class CreateFeedbacks < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    create_table_sql = "CREATE TABLE `feedbacks` (
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `account_id` bigint(20) NOT NULL,
        `user_id` bigint(20) NOT NULL,
        `parent_context_id` bigint(20) DEFAULT NULL,
        `context_id` bigint(20) NOT NULL,
        `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
        `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        `feature_type` tinyint NOT NULL,
        `sentiment` tinyint NOT NULL,
        PRIMARY KEY (`id`),
        KEY `index_account_id_user_id` (`account_id`, `user_id`, `parent_context_id`, `context_id`, `feature_type`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'feedbacks' })
  end
  def self.down
    drop_table_sql = 'DROP TABLE feedbacks;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
