# frozen_string_literal: true
class CreateSolutionArticleTemplates < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `solution_article_templates` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `title` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
      `description` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci DEFAULT NULL,
      `content` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci,
      `content_un_html` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci,
      `account_id` bigint(20) unsigned NOT NULL,
      `deleted` tinyint(1) NOT NULL DEFAULT '0',
      `deleted_at` datetime DEFAULT NULL,
      `created_by_id` bigint(20) NOT NULL,
      `modified_by_id` bigint(20) DEFAULT NULL,
      `created_at` datetime NOT NULL,
      `updated_at` datetime NOT NULL,
      PRIMARY KEY (`id`, `account_id`),
      KEY `idx_article_templates_account_deleted` (`account_id`, `deleted`),
      KEY `idx_article_templates_account_created_at` (`account_id`, `created_at`)
    )
    ENGINE=InnoDB
    DEFAULT CHARSET=utf8mb4
    COLLATE=utf8mb4_unicode_ci
    /*!50100 PARTITION BY HASH (`account_id`)
    PARTITIONS 128 */;"

    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'solution_article_templates' })
  end

  def self.down
    drop_table_sql = 'DROP TABLE solution_article_templates;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql, table_name: 'solution_article_templates' })
  end
end
