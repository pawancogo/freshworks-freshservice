# frozen_string_literal: true
class CreateLanguageMappingsTable < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `language_mappings` (
    `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
    `account_id` bigint(20) unsigned NOT NULL,
    `workspace_id` int(11) NOT NULL,
    `language` varchar(16) NOT NULL,
    `module_type` varchar(255) NOT NULL,
    `status` tinyint UNSIGNED,
    `updated_by` bigint(20) unsigned NOT NULL,
    `api_name` varchar(255),
    `created_at` datetime,
    `updated_at` datetime,
     PRIMARY KEY (`id`, `account_id`),
     UNIQUE KEY `index_on_acc_workspace_lang_module` (`account_id`, `workspace_id`, `language`, `module_type`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    PARTITION BY HASH(account_id) PARTITIONS 128;"
    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'language_mappings' } )
  end

  def self.down
    drop_table_sql = 'DROP TABLE `language_mappings`;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
