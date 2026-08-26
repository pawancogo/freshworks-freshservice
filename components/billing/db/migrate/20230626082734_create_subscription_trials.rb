# frozen_string_literal: true
class CreateSubscriptionTrials < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `subscription_trials` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `ends_at` datetime NOT NULL,
      `entity_type` tinyint UNSIGNED NOT NULL,
      `entity_id` bigint(20),
      `status` tinyint UNSIGNED NOT NULL,
      `created_at` datetime(6) NOT NULL,
      `updated_at` datetime(6) NOT NULL,
      PRIMARY KEY (`id`, `account_id`),
      KEY `index_subscription_trials_on_acc_id_status_entity_type_entity_id` (`account_id`, `status`, `entity_type`, `entity_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'subscription_trials'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE subscription_trials;'
    MigrationTemplates.execute!('alter_table', { sql: alter_table_sql })
  end
end
