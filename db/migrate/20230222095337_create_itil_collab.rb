class CreateItilCollab < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `itil_collabs` (
    `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
    `account_id` bigint(20) NOT NULL,
    `channel` tinyint(4) UNSIGNED NOT NULL DEFAULT 0,
    `context_id` bigint(20) NOT NULL,
    `context_type` varchar(255) NOT NULL,
    `created_by` bigint(20) NOT NULL,
    `created_at` datetime,
    `updated_at` datetime,
    PRIMARY KEY (`id`),
    KEY `index_itil_collabs_on_account_and_channel_and_context` (`account_id`, `channel`, `context_id`, `context_type`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"

    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'itil_collabs' })
  end

  def self.down
    drop_table_sql = "DROP TABLE itil_collabs;"
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
