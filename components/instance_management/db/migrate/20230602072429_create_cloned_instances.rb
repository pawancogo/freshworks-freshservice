# frozen_string_literal: true
class CreateClonedInstances < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `cloned_instances` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `name` varchar(255) NOT NULL,
      `description` text DEFAULT NULL,
      `status` int DEFAULT 0,
      `clone_type` tinyint DEFAULT NULL,
      `source_account_id` bigint(20) NOT NULL,
      `parent_account_id` bigint(20) DEFAULT NULL,
      `cloned_account_id` bigint(20) DEFAULT NULL,
      `last_sync_by` bigint(20) DEFAULT NULL,
      `created_by` bigint(20) DEFAULT NULL,
      `updated_by` bigint(20) DEFAULT NULL,
      `last_sync_at` datetime DEFAULT NULL,
      `last_error_msg` text DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_cloned_instances_on_source_account_id` (`source_account_id`, `cloned_account_id`),
             KEY `index_cloned_instances_on_name` (`name`, `parent_account_id`, `cloned_account_id` )
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
                                  sql: create_table_sql,
                                  table_name: 'cloned_instances'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE cloned_instances;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
