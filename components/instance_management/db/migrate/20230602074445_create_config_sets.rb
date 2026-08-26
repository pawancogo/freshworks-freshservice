# frozen_string_literal: true
class CreateConfigSets < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `config_sets` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `name` varchar(255) NOT NULL,
      `linked_config_set_id` bigint(20) DEFAULT NULL,
      `description` text DEFAULT NULL,
      `account_id` bigint(20) NOT NULL,
      `workspace_id` bigint(20) DEFAULT NULL,
      `source_account_id` bigint(20) DEFAULT NULL,
      `target_account_id` bigint(20) DEFAULT NULL,
      `source_instance_id` bigint(20) NOT NULL,
      `target_instance_id` bigint(20) NOT NULL,
      `operation_type` tinyint NOT NULL,
      `status` tinyint NOT NULL,
      `created_by` bigint(20) DEFAULT NULL,
      `updated_by` bigint(20) DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`, `account_id`),
      UNIQUE KEY `index_config_sets_on_operation_type_name` (`account_id`, `workspace_id`, `operation_type`, `name`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
                                  sql: create_table_sql,
                                  table_name: 'config_sets'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE config_sets;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
