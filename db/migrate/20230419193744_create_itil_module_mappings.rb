# frozen_string_literal: true
class CreateItilModuleMappings < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    sql_statement = 'CREATE TABLE `itil_module_mappings` (
                    `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
                    `account_id` bigint(20) NOT NULL,
                    `primary_item_id` bigint(20) NOT NULL,
                    `primary_item_type` varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
                    `secondary_item_id` bigint(20) NOT NULL,
                    `secondary_item_type` varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
                    `created_at` datetime NOT NULL,
                    `updated_at` datetime NOT NULL,
                    PRIMARY KEY (`id`, `account_id`),
                    UNIQUE KEY `index_acc_id_primary_secondary` (`account_id`,`primary_item_id`,`primary_item_type`,`secondary_item_id`,`secondary_item_type`),
                    KEY `index_itil_module_mappings_on_account_and_primary_type` (`account_id`,`primary_item_id`,`primary_item_type`,`secondary_item_type`),
                    KEY `index_itil_module_mappings_on_account_and_secondary_type` (`account_id`,`secondary_item_id`,`secondary_item_type`,`primary_item_type`))
                    ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;'
    MigrationTemplates.execute!('create_table', {sql: sql_statement, table_name: 'itil_module_mappings'})
  end

  def self.down
    sql_statement = 'DROP TABLE itil_module_mappings;'
    MigrationTemplates.execute!('alter_table', sql: sql_statement)
  end
end
