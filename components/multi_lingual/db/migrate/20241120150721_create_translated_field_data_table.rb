# frozen_string_literal: true
class CreateTranslatedFieldDataTable < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `translated_field_data` (
		`id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
		`account_id` bigint(20) unsigned NOT NULL,
		`workspace_id` int(11) NOT NULL,
		`entity_id` bigint(20) NOT NULL,
		`entity_type` varchar(255) NOT NULL,
		`language` varchar(16) NOT NULL,
		`translated_values` JSON,
		`created_at` datetime,
		`updated_at` datetime,
		`outdated` boolean DEFAULT false,
		`language_mapping_id` bigint(20) unsigned,
		`vc_string_01` varchar(255) AS (
		  CASE
		    WHEN `entity_type` = 'Catalog::Item' THEN JSON_UNQUOTE(JSON_EXTRACT(translated_values, '$.translated_name'))
		    ELSE NULL
		  END
		) STORED,
		`vc_string_02` varchar(255) AS (
		  CASE
		    WHEN `entity_type` = 'Catalog::Item' THEN JSON_UNQUOTE(JSON_EXTRACT(translated_values, '$.translated_short_description'))
		    ELSE NULL
		  END
		) STORED,
		PRIMARY KEY (`id`, `account_id`),
		UNIQUE KEY `index_on_acc_workspace_lang_entity` (`account_id`, `workspace_id`, `language`, `entity_type`, `entity_id`),
		KEY `index_on_acc_workspace_and_lang_mapping` (`account_id`, `workspace_id`, `language_mapping_id`)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
		PARTITION BY HASH(account_id) PARTITIONS 128;"
    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'translated_field_data' })
  end

  def self.down
    drop_table_sql = 'DROP TABLE `translated_field_data`;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
