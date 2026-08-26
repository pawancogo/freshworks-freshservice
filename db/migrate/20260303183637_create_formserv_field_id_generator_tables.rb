# frozen_string_literal: true

class CreateFormservFieldIdGeneratorTables < ActiveRecord::Migration[7.0]
  shard :none

  def self.up
    field_generator_sql = <<-SQL
    CREATE TABLE `formserv_field_id_generator` (
      `id` bigint NOT NULL AUTO_INCREMENT,
      `account_id` bigint NOT NULL,
      `stub` char(1) COLLATE utf8mb3_unicode_ci NOT NULL DEFAULT 'a',
      PRIMARY KEY (`id`),
      UNIQUE KEY idx_stub (stub)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;
    SQL

    choice_generator_sql = <<-SQL
    CREATE TABLE `formserv_field_choice_id_generator` (
      `id` bigint NOT NULL AUTO_INCREMENT,
      `account_id` bigint NOT NULL,
      `display_id` bigint NOT NULL,
      `stub` char(1) COLLATE utf8mb3_unicode_ci NOT NULL DEFAULT 'a',
      PRIMARY KEY (`id`),
      UNIQUE KEY idx_stub (stub)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;
    SQL

    MigrationTemplates.execute!('create_table', { sql: field_generator_sql, table_name: 'formserv_field_id_generator' })
    MigrationTemplates.execute!('create_table', { sql: choice_generator_sql, table_name: 'formserv_field_choice_id_generator' })
  end

  def self.down
    MigrationTemplates.execute!('alter_table', { sql: 'DROP TABLE `formserv_field_id_generator`;' })
    MigrationTemplates.execute!('alter_table', { sql: 'DROP TABLE `formserv_field_choice_id_generator`;' })
  end
end
