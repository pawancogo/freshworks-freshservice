# frozen_string_literal: true
class CreateInstanceConfiguration < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `instance_configurations` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `workspace_api_name` varchar(255) NOT NULL,
      `entity_id` varchar(255) DEFAULT NULL,
      `entity_api_name` varchar(255) NOT NULL,
      `entity_type` varchar(255) DEFAULT NULL,
      `module_type` varchar(255) NOT NULL,
      `title` varchar(255) NOT NULL,
      `created_by` bigint(20) DEFAULT NULL,
      `updated_by` bigint(20) DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`, `account_id`),
      UNIQUE KEY `index_instance_configurations_on_module_type` (`account_id`, `workspace_api_name`, `module_type`, `entity_api_name`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
                                  sql: create_table_sql,
                                  table_name: 'instance_configurations'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE instance_configurations;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
