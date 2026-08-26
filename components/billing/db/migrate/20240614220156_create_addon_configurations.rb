# frozen_string_literal: true
class CreateAddonConfigurations < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    create_table_sql = "CREATE TABLE `addon_configurations` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `non_recurring_addon` bigint NOT NULL,
      `auto_recharge_enabled` boolean DEFAULT false,
      `recharge_quantity` int DEFAULT NULL,
      `config` json,
      `created_at` datetime(6) NOT NULL,
      `updated_at` datetime(6) NOT NULL,
      PRIMARY KEY (`id`, `account_id`),
      KEY `index_addon_configuration_acc_id_addon` (`account_id`, `non_recurring_addon`),
      KEY `index_addon_configurations_on_account_id` (`account_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'addon_configurations'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE addon_configurations;'
    MigrationTemplates.execute!('alter_table', { sql: alter_table_sql })
  end
end
