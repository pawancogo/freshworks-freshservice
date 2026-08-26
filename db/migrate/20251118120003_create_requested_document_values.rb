# frozen_string_literal: true

class CreateRequestedDocumentValues < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = <<-SQL
      CREATE TABLE `requested_document_values` (
        `id` bigint unsigned NOT NULL AUTO_INCREMENT,
        `account_id` bigint NOT NULL,
        `template_form_id` bigint DEFAULT NULL,
        `requested_document_id` bigint NOT NULL,
        `cf_str` json DEFAULT NULL,
        `cf_text` json DEFAULT NULL,
        `cf_int` json DEFAULT NULL,
        `cf_decimal` json DEFAULT NULL,
        `cf_date` json DEFAULT NULL,
        `cf_boolean` json DEFAULT NULL,
        `cf_lookup` json DEFAULT NULL,
        `cf_dropdown` json DEFAULT NULL,
        `cf_msf` json DEFAULT NULL,
        PRIMARY KEY (`id`, `account_id`),
        UNIQUE KEY `index_on_account_id_requested_document_id` (`account_id`,`requested_document_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
      PARTITION BY HASH(account_id) PARTITIONS 128;
    SQL

    MigrationTemplates.execute!('create_table', {
      sql: sql,
      table_name: 'requested_document_values'
    })
  end

  def self.down
    MigrationTemplates.execute!('alter_table', { sql: 'DROP TABLE `requested_document_values`;' })
  end
end

