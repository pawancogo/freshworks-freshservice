# frozen_string_literal: true

class CreateConfigSetItem < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `config_set_items` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `config_set_id` bigint(20) NOT NULL,
      `entity_id` VARCHAR(255) DEFAULT NULL,
      `entity_type` varchar(255) DEFAULT NULL,
      `entity_api_name` varchar(255) NOT NULL,
      `module_type` varchar(255) NOT NULL,
      `title` varchar(255) NOT NULL,
      `workspace_api_name` varchar(255) NOT NULL,
      `action_type` tinyint,
      `status` tinyint DEFAULT 0,
      `validation_message` text,
      `dependency` boolean DEFAULT false,
      `created_by` bigint(20),
      `updated_by` bigint(20),
      `created_at` datetime NOT NULL,
      `updated_at` datetime NOT NULL,
      PRIMARY KEY (`id`, `account_id`),
      UNIQUE KEY `index_config_set_item_on_config_set_id_entity_api_name` (`account_id`, `config_set_id`, `workspace_api_name`, `module_type`, `entity_api_name`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
                                  sql: create_table_sql,
                                  table_name: 'config_set_items'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE config_set_items;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
