# frozen_string_literal: true
class CreateRequests < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `time_off_requests`(
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `user_id` bigint(20) NOT NULL,
        `account_id` bigint(20) NOT NULL,
        `start_date` datetime NOT NULL,
        `end_date` datetime NOT NULL,
        `requested_by_id` bigint(20) NOT NULL,
        `created_at` datetime NOT NULL,
        `updated_at` datetime NOT NULL,
        PRIMARY KEY (`id`),
        KEY `index_time_off_requests_on_account_id_user_id_start_date` (`account_id`,`user_id`, `start_date`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci"

    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'time_off_requests'
    })

  end

  def self.down
    sql = <<~SQL
          DROP TABLE time_off_requests;
        SQL

    MigrationTemplates.execute!('alter_table', {
      sql: sql }
    )
  end
end
