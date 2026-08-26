class CreateDocumentTemplates < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `document_templates` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `name` varchar(255) NOT NULL,
      `description` text CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
      `state` tinyint(4) UNSIGNED DEFAULT 0,
      `workspace_id` int(11) DEFAULT 2 NOT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_doc_templates_on_acc_and_ws_and_name` (`account_id`,`workspace_id` ,`name`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", { sql: create_table_sql, table_name: "document_templates" })
  end

  def self.down
    alter_table_sql = "DROP TABLE document_templates;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
