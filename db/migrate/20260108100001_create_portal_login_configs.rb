# frozen_string_literal: true

class CreatePortalLoginConfigs < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `portal_login_configs` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) unsigned NOT NULL,
      `portal_id` bigint(20) unsigned NOT NULL,
      `login_type` tinyint(4) NOT NULL DEFAULT 1,
      `login_configs` json DEFAULT NULL,
      `created_at` datetime NOT NULL,
      `updated_at` datetime NOT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_portal_login_configs_on_account_id_and_portal_id` (`account_id`, `portal_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"

    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'portal_login_configs'
    })
  end

  def self.down
    MigrationTemplates.execute!('alter_table', { sql: 'DROP TABLE `portal_login_configs`;' })
  end
end
