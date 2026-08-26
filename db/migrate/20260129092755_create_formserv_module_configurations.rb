# frozen_string_literal: true

class CreateFormservModuleConfigurations < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = <<-SQL
      CREATE TABLE `formserv_module_configurations` (
        `id` bigint NOT NULL AUTO_INCREMENT,
        `module_name` varchar(255) NOT NULL,
        `account_id` bigint NOT NULL,
        `write_mode` int DEFAULT 0,
        `read_mode` int DEFAULT 0,
        `created_at` datetime NOT NULL,
        `updated_at` datetime NOT NULL,
        PRIMARY KEY (`id`),
        UNIQUE KEY `index_on_account_id_and_module_name` (`account_id`,`module_name`)
      ) ENGINE=InnoDB AUTO_INCREMENT=90 DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_unicode_ci;
    SQL

    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'formserv_module_configurations' })
  end

  def self.down
    drop_table_sql = 'DROP TABLE formserv_module_configurations;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
