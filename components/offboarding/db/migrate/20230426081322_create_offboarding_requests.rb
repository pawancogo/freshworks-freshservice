# frozen_string_literal: true
class CreateOffboardingRequests < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `offboarding_requests` (
      `id` bigint unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint unsigned NOT NULL,
      `status` tinyint DEFAULT 1,
      `actors_resp_status` varchar(255),
      `request_data` json NOT NULL,
      `requester_id` bigint NOT NULL,
      `ticket_id` bigint NOT NULL,
      `display_id` bigint NOT NULL,
      `created_at` datetime,
      `updated_at` datetime,
       PRIMARY KEY (`id`, `account_id`),
       UNIQUE INDEX `index_offboarding_requests_on_account_id_and_display_id`  (`account_id`, `display_id`),
       INDEX `index_offboarding_requests_on_account_id_requester_id_status`  (`account_id`, `requester_id`, `status`))
       ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'offboarding_requests'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE offboarding_requests;'
    MigrationTemplates.execute!('alter_table', { sql: alter_table_sql })
  end
end
