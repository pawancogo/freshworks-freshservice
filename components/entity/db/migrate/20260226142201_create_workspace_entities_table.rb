# frozen_string_literal: true

class CreateWorkspaceEntitiesTable < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = <<~SQL.squish
      CREATE TABLE `workspace_entities` (
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `account_id` bigint(20) unsigned NOT NULL,
        `workspace_id` bigint(20) unsigned NOT NULL,
        `entity_id` bigint(20) unsigned NOT NULL,
        `created_at` datetime NOT NULL,
        PRIMARY KEY (`id`, `account_id`),
        UNIQUE KEY `index_workspace_entities_on_account_workspace_entity`
          (`account_id`, `workspace_id`, `entity_id`),
        KEY `index_workspace_entities_on_entity_id` (`entity_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
      /*!50100 PARTITION BY HASH (account_id) PARTITIONS 128 */;
    SQL
    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'workspace_entities' })
  end

  def self.down
    MigrationTemplates.execute!('alter_table', sql: 'DROP TABLE `workspace_entities`;')
  end
end
