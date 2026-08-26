class CreateTicketArchivedData < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    sql = "CREATE TABLE `ticket_archived_data` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `workspace_id` int(11) DEFAULT 2,
      `ticket_id` bigint(20) NOT NULL,
      `ticket_display_id` bigint(20) NOT NULL,
      `lego_uuid` varchar(255) NOT NULL,
      `created_at` datetime NOT NULL,
      `updated_at` datetime NOT NULL,
      `meta_data` text NOT NULL,
      PRIMARY KEY (`id`, `account_id`),
      UNIQUE KEY `index_ticket_archived_data_on_account_id_ticket_id` (`account_id`, `ticket_id`),
      KEY `index_ticket_archived_data_on_account_id_workspace_id` (`account_id`, `workspace_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
      PARTITION BY HASH(account_id) PARTITIONS 128;"
    MigrationTemplates.execute!('create_table', { sql: sql, table_name: 'ticket_archived_data' })
  end

  def self.down
    drop_table :ticket_archived_data
  end
end
