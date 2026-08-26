# frozen_string_literal: true
class CreateOffboardingData < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `offboarding_data` (
      `id` bigint NOT NULL AUTO_INCREMENT PRIMARY KEY,
      `account_id` bigint unsigned NOT NULL,
      `requestable_id` bigint NOT NULL,
      `requestable_type` varchar(255) NOT NULL,
      `actor_id` tinyint,
      `created_at` datetime,
      `updated_at` datetime,
      `field_data` json,
      `asset_data` json,
      `software_data` json,
      INDEX `index_on_account_id_requestable_id_requestable_type_actor_id`  (`account_id`, `requestable_id`, `requestable_type`, `actor_id`))
      ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'offboarding_data'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE offboarding_data;'
    MigrationTemplates.execute!('alter_table', { sql: alter_table_sql })
  end
end
