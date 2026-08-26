# frozen_string_literal: true
class CreateDkimConfigs < ActiveRecord::Migration[5.2]
  shard :none
  
  def self.up
    create_table_sql = "CREATE TABLE `dkim_configs` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `email_domain` varchar(255) NOT NULL,
      `status` tinyint unsigned DEFAULT '0' NOT NULL,
      `dkim_config` json DEFAULT NULL,
      `selector` tinyint unsigned,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_dkim_configs_on_account_id_and_domain` (`account_id`,`email_domain`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", {
                              sql: create_table_sql,
                              table_name: "dkim_configs"
    })
  end
  
  def self.down
    alter_table_sql = "DROP TABLE dkim_configs;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
