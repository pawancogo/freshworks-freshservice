# frozen_string_literal: true
class CreateAssetAssignmentActivities < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = 'CREATE TABLE `asset_assignment_activities` (
    `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
    `account_id` bigint(20) NOT NULL,
    `asset_id` bigint(20) NOT NULL,
    `assignment_activity_id` bigint(20) NOT NULL,
    `created_at` datetime NOT NULL,
    `updated_at` datetime NOT NULL,
    PRIMARY KEY (`id`),
    KEY `index_assignment_activities_on_account_id_and_asset_id` (`account_id`, `asset_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;'
    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'asset_assignment_activities' })
  end

  def self.down
    drop_table_sql = 'DROP TABLE asset_assignment_activities;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
