# frozen_string_literal: true

class CreateEntitiesTable < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = <<~SQL.squish
      CREATE TABLE `entities` (
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `account_id` bigint(20) unsigned NOT NULL,
        `name` varchar(255) NOT NULL,
        `description` varchar(2000) DEFAULT NULL,
        `metadata` json DEFAULT NULL,
        `primary` tinyint(1) NOT NULL DEFAULT 0,
        `status` tinyint(1) unsigned NOT NULL DEFAULT 0,
        `display_id` bigint(20) unsigned NOT NULL,
        `created_by` bigint(20) unsigned NOT NULL,
        `created_at` datetime NOT NULL,
        `updated_at` datetime NOT NULL,
        PRIMARY KEY (`id`, `account_id`),
        UNIQUE KEY `index_entities_on_account_id_and_name` (`account_id`, `name`),
        UNIQUE KEY `index_entities_on_account_id_and_display_id` (`account_id`, `display_id`),
        KEY `index_entities_on_account_id_and_status` (`account_id`, `status`),
        KEY `index_entities_on_created_by` (`created_by`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
      /*!50100 PARTITION BY HASH (account_id) PARTITIONS 128 */;
    SQL
    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'entities' })
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_entities_display_id)
  end

  def self.down
    MigrationTemplates.execute!('alter_table', sql: 'DROP TABLE `entities`;')
  end
end
