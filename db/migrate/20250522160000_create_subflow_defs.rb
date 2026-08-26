# frozen_string_literal: true
class CreateSubflowDefs < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = <<-SQL
      CREATE TABLE `subflow_defs` (
        `id` bigint NOT NULL AUTO_INCREMENT,
        `workflow_id` bigint DEFAULT NULL,
        `account_id` bigint DEFAULT NULL,
        `wf_node` int DEFAULT NULL,
        `input_data` text CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci,
        `output_data` text CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci,
        `flow` text CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci,
        `created_at` datetime NOT NULL,
        `updated_at` datetime NOT NULL,
        `additional_config` text CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci,
        PRIMARY KEY (`id`),
        KEY `index_subflow_defs_on_account_id_and_workflow_id` (`account_id`,`workflow_id`)
      ) ENGINE=InnoDB AUTO_INCREMENT=90 DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_unicode_ci;
    SQL

    MigrationTemplates.execute!('create_table', {
      sql: alter_table_sql,
      table_name: 'subflow_defs'
    })
  end

  def self.down
    MigrationTemplates.execute!('alter_table', { sql: 'DROP TABLE `subflow_defs`;' })
  end
end
