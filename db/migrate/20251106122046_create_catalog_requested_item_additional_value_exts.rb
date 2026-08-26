class CreateCatalogRequestedItemAdditionalValueExts < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `catalog_requested_item_additional_value_exts` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `requested_item_id` bigint(20) NOT NULL,
      `account_id` bigint(20) NOT NULL,
      `richtext_ri_01` MEDIUMTEXT DEFAULT NULL,
      `richtext_ri_02` MEDIUMTEXT DEFAULT NULL,
      `richtext_ri_03` MEDIUMTEXT DEFAULT NULL,
      `richtext_ri_04` MEDIUMTEXT DEFAULT NULL,
      `richtext_ri_05` MEDIUMTEXT DEFAULT NULL,
      `richtext_ri_06` MEDIUMTEXT DEFAULT NULL,
      `richtext_ri_07` MEDIUMTEXT DEFAULT NULL,
      `richtext_ri_08` MEDIUMTEXT DEFAULT NULL,
      `richtext_ri_09` MEDIUMTEXT DEFAULT NULL,
      `richtext_ri_10` MEDIUMTEXT DEFAULT NULL,
      `formulas` JSON DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
       PRIMARY KEY (`id`, `account_id`),
       UNIQUE KEY `index_catalog_req_item_add_values_ext_on_account_item` (`account_id`, `requested_item_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    /*!50100 PARTITION BY HASH (account_id)
    PARTITIONS 128 */;"
    MigrationTemplates.execute!("create_table", {
                                  sql: create_table_sql,
                                  table_name: "catalog_requested_item_additional_value_exts"
    })
  end

  def self.down
    alter_table_sql = "DROP TABLE catalog_requested_item_additional_value_exts;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
