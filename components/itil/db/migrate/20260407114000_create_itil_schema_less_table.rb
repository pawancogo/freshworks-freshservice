class CreateItilSchemaLessTable < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = <<~SQL
      CREATE TABLE `itil_schema_less_details` (
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `account_id` bigint(20) DEFAULT NULL,
        `workspace_id` bigint(20) DEFAULT NULL,
        `itil_type` varchar(255) NOT NULL,
        `itil_id` bigint(20) DEFAULT NULL,
        `bigint_col01` bigint(20) DEFAULT NULL,
        `bigint_col02` bigint(20) DEFAULT NULL,
        `bigint_col03` bigint(20) DEFAULT NULL,
        `decimal_col01` decimal(18, 4) DEFAULT NULL,
        `decimal_col02` decimal(18, 4) DEFAULT NULL,
        `decimal_col03` decimal(18, 4) DEFAULT NULL,
        `text_col01` text,
        `text_col02` text,
        `text_col03` text,
        `created_at` datetime NOT NULL,
        `updated_at` datetime NOT NULL,
        PRIMARY KEY (`id`),
        KEY `idx_account_workspace_type_id` (`account_id`, `workspace_id`, `itil_type`, `itil_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
    SQL

    MigrationTemplates.execute!('create_table', sql: create_table_sql, table_name: 'itil_schema_less_details')
  end

  def self.down
    drop_table_sql = 'DROP TABLE itil_schema_less_details;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
