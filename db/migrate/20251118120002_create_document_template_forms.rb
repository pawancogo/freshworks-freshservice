# frozen_string_literal: true

class CreateDocumentTemplateForms < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = <<-SQL
      CREATE TABLE `document_template_forms` (
        `id` bigint unsigned NOT NULL AUTO_INCREMENT,
        `account_id` bigint NOT NULL,
        `name` varchar(255) DEFAULT NULL,
        `description` varchar(255) DEFAULT NULL,
        `version` smallint unsigned DEFAULT NULL,
        `active` tinyint(1) DEFAULT NULL,
        `deleted` tinyint(1) DEFAULT NULL,
        `service_form_id` varchar(255) DEFAULT NULL,
        `created_at` datetime NOT NULL,
        `updated_at` datetime NOT NULL,
        `serialized_form` mediumblob,
        `template_id` bigint,
        PRIMARY KEY (`id`, `account_id`),
        UNIQUE KEY `index_on_account_id_template_id` (`account_id`, `template_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
    SQL

    MigrationTemplates.execute!('create_table', {
      sql: sql,
      table_name: 'document_template_forms'
    })
  end

  def self.down
    MigrationTemplates.execute!('alter_table', { sql: 'DROP TABLE `document_template_forms`;' })
  end
end

