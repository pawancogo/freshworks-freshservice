# frozen_string_literal: true

class CreateAssetCandidates < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `asset_candidates` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `source_id` bigint(20) NOT NULL,
      `source_type` tinyint unsigned NOT NULL,
      `meta` json DEFAULT NULL,
      `discovered_asset_name` varchar(255),
      `asset_id` bigint(20) unsigned,
      `deleted` boolean DEFAULT false,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`),
      KEY `index_asset_candidate_on_account_id_and_asset_id` (`account_id`,`asset_id`),
      KEY `index_asset_candidate_on_account_id_source_id_source_type` (`account_id`,`source_id`,`source_type`),
      UNIQUE KEY `index_asset_candidate_on_account_id_source_id_asset_name` (`account_id`, `source_id`, `discovered_asset_name`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", {
      sql: create_table_sql,
      table_name: "asset_candidates"
    })
  end

  def self.down
    alter_table_sql = "DROP TABLE asset_candidates;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
