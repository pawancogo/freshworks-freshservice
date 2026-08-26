class CreateWorkspaceAccesses < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = 'CREATE TABLE `workspace_accesses`(
      `id` bigint NOT NULL AUTO_INCREMENT,
      `account_id` bigint NOT NULL,
      `workspace_id` bigint NOT NULL,
      `access_id` bigint NOT NULL,
      `created_at` datetime NOT NULL,
      `updated_at` datetime NOT NULL,
      PRIMARY KEY (`id`, `account_id`),
      KEY `index_workspace_accesses_acc_id_ws_id_access_id` (`account_id`, `workspace_id`, `access_id`),
      KEY `index_workspace_accesses_acc_id_access_id` (`account_id`, `access_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin
    PARTITION BY HASH(account_id) PARTITIONS 128;'

    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'workspace_accesses'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE workspace_accesses;'

    MigrationTemplates.execute!('alter_table', {
      sql: alter_table_sql
    })
  end
end
