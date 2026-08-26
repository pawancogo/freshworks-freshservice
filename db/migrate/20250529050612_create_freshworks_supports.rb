class CreateFreshworksSupports < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `freshworks_supports` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `role_configuration` TEXT,
      `access_end_date` datetime NOT NULL,
      `active` boolean DEFAULT false,
      `created_by` bigint(20) DEFAULT NULL,
      `updated_by` bigint(20) DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`, `account_id`),
      UNIQUE KEY `index_freshworks_supports_on_account_id` (`account_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", { sql: create_table_sql, table_name: "freshworks_supports"})
  end

  def self.down
    alter_table_sql = "DROP TABLE freshworks_supports;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
