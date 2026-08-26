class CreateDataMigrations < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    create_table_sql = "CREATE TABLE `data_migrations` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `migration_type` integer(11) NOT NULL,
      `created_by` bigint(20) NOT NULL,
      `status` integer(11) NOT NULL,
      `data` json DEFAULT NULL,
      `config` json DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`, `account_id`),
      KEY `index_account_id_migration_type_status` (`account_id`, `migration_type`, `status`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", {
      sql: create_table_sql,
      table_name: "data_migrations"
    })
  end

  def self.down
    alter_table_sql = "DROP TABLE data_migrations;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
