class CreateItilWatchers < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `itil_watchers` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `user_id` bigint(20) NOT NULL,
      `watchable_id` bigint(20) NOT NULL,
      `watchable_type` varchar(255) COLLATE utf8_unicode_ci NOT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`, `account_id`),
      UNIQUE KEY `index_account_id_and_user_id_and_watchable_id_and_type` (`account_id`,`user_id`,`watchable_id`,`watchable_type`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", {
                              sql: create_table_sql,
                              table_name: "itil_watchers"
    })
  end

  def self.down
    alter_table_sql = "DROP TABLE itil_watchers;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
