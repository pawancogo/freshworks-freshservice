# frozen_string_literal: true
class CreateAssetAssignmentHistories < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = 'CREATE TABLE `asset_assignment_histories` (
    `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
    `account_id` bigint(20) NOT NULL,
    `assigned_by` bigint(20) NOT NULL,
    `unassigned_by` bigint(20) DEFAULT NULL,
    `assigned_on` datetime DEFAULT NULL,
    `assigned_till` datetime DEFAULT NULL,
    `asset_id` bigint(20) NOT NULL,
    `user_id` bigint(20) NOT NULL,
    `created_at` datetime NOT NULL,
    `updated_at` datetime NOT NULL,
    PRIMARY KEY (`id`),
    KEY `index_assignment_history_on_account_id_and_asset_id` (`account_id`, `asset_id`),
    KEY `index_assignment_history_on_account_id_and_user_id` (`account_id`, `user_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;'

    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'asset_assignment_histories' })
  end

  def self.down
    drop_table_sql = 'DROP TABLE asset_assignment_histories;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
