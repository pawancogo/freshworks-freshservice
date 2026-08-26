# frozen_string_literal: true
class CreateIntelligentAssignmentPolicies < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = <<~SQL
      CREATE TABLE `assignment_policies` (
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `name` varchar(255),
        `description` text,
        `account_id` bigint(20),
        `data` text,
        `position` int,
        `active` boolean DEFAULT true,
        `module_type` tinyint(1) DEFAULT 0 NOT NULL,
        `workspace_id` int DEFAULT 2,
        `api_name` varchar(255),
        `created_by` bigint(20),
        `updated_by` bigint(20),
        `created_at` datetime NOT NULL,
        `updated_at` datetime NOT NULL,
        PRIMARY KEY (`id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;
    SQL

    MigrationTemplates.execute!('create_table', sql: create_table_sql, table_name: 'assignment_policies')

    index_sql_1 = 'CREATE UNIQUE INDEX index_assignment_policies_on_pt_accid_apiname ON assignment_policies (`account_id`,`workspace_id`,`module_type`,`api_name`);'
    MigrationTemplates.execute!('alter_table', sql: index_sql_1)

    index_sql_2 = 'CREATE UNIQUE INDEX index_on_acc_id_module_type_name_ws_id ON assignment_policies (`account_id`,`module_type`,`name`,`workspace_id`);'
    MigrationTemplates.execute!('alter_table', sql: index_sql_2)
  end

  def self.down
    drop_table_sql = 'DROP TABLE assignment_policies;'
    MigrationTemplates.execute!('alter_table', sql: drop_table_sql)
  end
end
