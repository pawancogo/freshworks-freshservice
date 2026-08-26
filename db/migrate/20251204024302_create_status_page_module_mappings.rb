# frozen_string_literal: true

class CreateStatusPageModuleMappings < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `status_page_module_mappings` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) unsigned NOT NULL,
      `status_page_id` bigint(20) unsigned NOT NULL,
      `module_id` bigint(20) unsigned NOT NULL,
      `module_type` tinyint(1) unsigned NOT NULL,
      `disruption_id` bigint(20) unsigned NOT NULL,
      PRIMARY KEY (`id`, `account_id`),
      UNIQUE KEY `index_sp_module_mappings_on_acc_id_module_type_module_id_sp_id` (`account_id`, `module_type`, `module_id`, `status_page_id`),
      KEY `index_sp_module_mappings_on_acc_id_module_type_sp_id` (`account_id`, `module_type`, `status_page_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
    /*!50100 PARTITION BY HASH (account_id)
    PARTITIONS 128 */;"

    MigrationTemplates.execute!('alter_table', sql: create_table_sql)
  end

  def self.down
    drop_table_sql = 'DROP TABLE status_page_module_mappings;'
    MigrationTemplates.execute!('alter_table', sql: drop_table_sql)
  end
end
