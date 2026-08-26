class CreatePartnerMigrations < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = "CREATE TABLE `partner_migrations` (
              `id` bigint(20) NOT NULL AUTO_INCREMENT,
              `account_id` bigint(20) NOT NULL,
              `domain` varchar(255) DEFAULT NULL,
              `partner_name` varchar(255) DEFAULT NULL,
              `migration_user_id` bigint(20) DEFAULT NULL,
              `token` varchar(255) DEFAULT NULL,
              `planned_start_date` datetime DEFAULT NULL,
              `planned_end_date` datetime DEFAULT NULL,
              `created_at` datetime DEFAULT NULL,
              `updated_at` datetime DEFAULT NULL,
              PRIMARY KEY (`id`),
              UNIQUE KEY `index_partner_migrations_on_account_id_token` (`account_id`, `token`)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {sql: sql, table_name: 'partner_migrations'})
  end

  def self.down
    sql = 'DROP TABLE partner_migrations;'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
