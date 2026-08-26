# frozen_string_literal: true

class CreatePortalVersions < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = 'CREATE TABLE `portal_versions` (
      `id` BIGINT(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) unsigned NOT NULL,
      `portal_id` bigint(20) unsigned NOT NULL,
      `content` json DEFAULT NULL,
      `published_by_id` bigint(20) unsigned DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      `description` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
      `title` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
      PRIMARY KEY (`id`),
      KEY `account_id` (`account_id`,`portal_id`)
    ) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;'
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'portal_versions'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE portal_versions;'
    MigrationTemplates.execute!('alter_table', {
      sql: alter_table_sql
    })
  end
end
