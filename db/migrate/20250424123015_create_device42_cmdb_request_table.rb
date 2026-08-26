# frozen_string_literal: true
class CreateDevice42CmdbRequestTable < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `device42_cmdb_requests` (
    `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
    `item_id` bigint(20) DEFAULT NULL,
    `requestable_type` varchar(255) COLLATE utf8_unicode_ci NOT NULL,
    `requestable_id` bigint(20) NOT NULL,
    `account_id` bigint(20) NOT NULL,
    `created_at` datetime DEFAULT NULL,
    `updated_at` datetime DEFAULT NULL,
    `from_date` datetime DEFAULT NULL,
    `to_date` datetime DEFAULT NULL,
    `requested_item_id` bigint(20) DEFAULT NULL,
    `quantity` int(11) DEFAULT NULL,
    `item_type` tinyint(4) NOT NULL DEFAULT '1',
    `added_by` tinyint(4) NOT NULL DEFAULT '0',
    PRIMARY KEY (`id`,`account_id`),
    UNIQUE KEY `index_device42_cmdb_requests_on_account_id_requestable_and_item` (`account_id`,`requestable_type`,`requestable_id`,`item_type`,`item_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
    PARTITION BY HASH(account_id) PARTITIONS 128;"
    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'device42_cmdb_requests' })
  end

  def self.down
    drop_table_sql = 'DROP TABLE device42_cmdb_requests;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
