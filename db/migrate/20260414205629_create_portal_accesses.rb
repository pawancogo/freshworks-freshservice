class CreatePortalAccesses < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = 'CREATE TABLE `portal_accesses`(
      `id` bigint NOT NULL AUTO_INCREMENT,
      `account_id` bigint NOT NULL,
      `portal_id` bigint NOT NULL,
      `visible_type` VARCHAR(255) NOT NULL,
      `visible_id` bigint NOT NULL,
      `created_at` datetime NOT NULL,
      `updated_at` datetime NOT NULL,
      PRIMARY KEY (`id`, `account_id`),
      KEY `index_portal_accesses_on_portal_visible` (`account_id`, `portal_id`, `visible_type`, `visible_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin
    PARTITION BY HASH(account_id) PARTITIONS 128;'

    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'portal_accesses'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE portal_accesses;'

    MigrationTemplates.execute!('alter_table', {
      sql: alter_table_sql
    })
  end
end
