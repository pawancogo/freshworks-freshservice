class CreateCatalogRequestedDocument < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `catalog_requested_documents` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `active` tinyint(1) DEFAULT '0',
      `requested_item_id` bigint(20) NOT NULL,
      `note_id` bigint(20) NOT NULL,
      `template_id` bigint(20) NOT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_requested_doc_on_acc_and_note_id` (`account_id`,`note_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", { sql: create_table_sql, table_name: "catalog_requested_documents" })
  end

  def self.down
    alter_table_sql = "DROP TABLE catalog_requested_documents;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
