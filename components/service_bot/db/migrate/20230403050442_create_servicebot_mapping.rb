# frozen_string_literal: true
class CreateServicebotMapping < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    create_table_sql = "CREATE TABLE `servicebot_mappings` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) unsigned NOT NULL,
      `mappable_id` bigint(20) unsigned NOT NULL,
      `external_group_id` bigint(20) unsigned NOT NULL,
      `channel` tinyint(3) unsigned NOT NULL,
      `additional_settings` json DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`),
      KEY `index_servicebot_mappings_on_account_id_and_channel` (`account_id`,`channel`),
      UNIQUE KEY `index_servicebot_mappings_on_acct_group_ext_group_id_channel` (`account_id`, `mappable_id`, `external_group_id`,`channel`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'servicebot_mappings'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE servicebot_mappings;'
    MigrationTemplates.execute!('alter_table', { sql: alter_table_sql })
  end
end