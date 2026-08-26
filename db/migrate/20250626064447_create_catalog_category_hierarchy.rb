# frozen_string_literal: true
class CreateCatalogCategoryHierarchy < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = <<~SQL
      CREATE TABLE `catalog_category_hierarchy` (
        `id` bigint NOT NULL AUTO_INCREMENT,
        `category_id` bigint NOT NULL,
        `item_count` smallint,
        `sub_category_level` tinyint,
        `order` VARCHAR(10) DEFAULT 'az',
        `account_id` bigint(20) NOT NULL,
        `workspace_id` bigint(20) DEFAULT NULL,
        `created_at` DATETIME DEFAULT NULL,
        `updated_at` DATETIME DEFAULT NULL,
         PRIMARY KEY (`id`, `account_id`),
        UNIQUE KEY `index_catalog_category_hierarchies_on_category_id` (`account_id`,`category_id`),
        KEY `idx_cch_on_account_and_workspace` (`account_id`,`workspace_id`,`category_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
    PARTITION BY HASH(account_id) PARTITIONS 128;
    SQL

    MigrationTemplates.execute!('create_table', sql: create_table_sql, table_name: 'catalog_category_hierarchy')
  end

  def self.down
    drop_table_sql = 'DROP TABLE catalog_category_hierarchy;'
    MigrationTemplates.execute!('alter_table', sql: drop_table_sql)
  end
end
