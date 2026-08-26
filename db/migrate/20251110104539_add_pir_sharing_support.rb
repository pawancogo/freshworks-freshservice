# frozen_string_literal: true

class AddPirSharingSupport < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    # Create itil_sharers table
    create_table_sql = "CREATE TABLE `itil_sharers` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `user_id` bigint(20) unsigned NOT NULL,
      `module_type` tinyint(1) unsigned NOT NULL,
      `module_id` bigint(20) unsigned NOT NULL,
      `account_id` bigint(20) unsigned NOT NULL,
      `created_at` datetime NOT NULL,
      `updated_at` datetime NOT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_itil_sharers_unique` (`account_id`, `module_type`, `module_id`, `user_id`),
      KEY `index_itil_sharers_on_account_user_module_type` (`account_id`, `user_id`, `module_type`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'itil_sharers'
    })

    # Add access_token column to post_incident_reports
    add_column_sql = 'ALTER TABLE post_incident_reports
      ADD COLUMN `access_token` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL AFTER `approval_status`,
      ADD UNIQUE INDEX `index_post_incident_reports_on_account_id_access_token` (`account_id`, `access_token`);'
    MigrationTemplates.execute!('alter_table', sql: add_column_sql)

    Sharding.run_on_all_shards do
      ActiveRecord::Base.connection.execute("insert ignore into schema_migrations values ('20251110104539')")
    end
  end

  def self.down
    # Drop itil_sharers table
    drop_table_sql = 'DROP TABLE itil_sharers;'
    MigrationTemplates.execute!('alter_table', sql: drop_table_sql)

    # Remove access_token column from post_incident_reports
    remove_column_sql = 'ALTER TABLE post_incident_reports
      DROP INDEX `index_post_incident_reports_on_account_id_access_token`,
      DROP COLUMN `access_token`;'
    MigrationTemplates.execute!('alter_table', sql: remove_column_sql)

    Sharding.run_on_all_shards do
      ActiveRecord::Base.connection.execute("delete from schema_migrations where version = '20251110104539'")
    end
  end
end

