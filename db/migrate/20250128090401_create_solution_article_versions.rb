class CreateSolutionArticleVersions < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = 'CREATE TABLE `solution_article_versions` (
      `id` bigint NOT NULL AUTO_INCREMENT,
      `title` varchar(255),
      `description` longtext,
      `status` tinyint(3),
      `article_id` bigint(20) NOT NULL,
      `account_id` bigint(20) NOT NULL,
      `created_at` datetime NOT NULL,
      `created_by` bigint(20),
      `updated_at` datetime NOT NULL,
      `updated_by` bigint(20),
      `additional_data` json,
      PRIMARY KEY (`id`),
      KEY `index_solution_article_versions_acc_id_article_id` (`account_id`,`article_id`),
      KEY `index_solution_article_versions_article_id` (`article_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;'
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'solution_article_versions'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE solution_article_versions;'
    MigrationTemplates.execute!('alter_table', {
      sql: alter_table_sql
    })
  end
end
