class CreateAttachmentMappings < ActiveRecord::Migration[6.1]
  shard :none
  # Add if needed UNIQUE KEY `index_on_acc_workspace_lang_module` (`account_id`, `ticket_id`, `attachment_id`)
  def self.up
    create_table_sql = "CREATE TABLE `attachment_mappings` (
    `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
    `account_id` bigint(20) unsigned NOT NULL,
    `attachment_id` bigint(20) NOT NULL,
    `ticket_id` bigint(20) NOT NULL,
    `created_at` datetime,
    `updated_at` datetime,
     PRIMARY KEY (`id`, `account_id`),
     UNIQUE KEY `index_attachment_mappings_on_acc_ticket_attachment` (`account_id`, `ticket_id`, `attachment_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    PARTITION BY HASH(account_id) PARTITIONS 128;"
    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'attachment_mappings' } )
  end

  def self.down
    drop_table_sql = 'DROP TABLE `attachment_mappings`;'
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
