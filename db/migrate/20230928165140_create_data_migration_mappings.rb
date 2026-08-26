class CreateDataMigrationMappings < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = 'CREATE TABLE `data_migration_mappings` (
    `id` bigint(20) NOT NULL AUTO_INCREMENT,
    `account_id` bigint(20) NOT NULL,
    `source_workspace_id` int(11) NOT NULL,
    `target_workspace_id` int(11) NOT NULL,
    `group_mappings` text DEFAULT NULL,
    `status` tinyint(3) unsigned DEFAULT \'0\',
    `created_at` datetime DEFAULT NULL,
    `updated_at` datetime DEFAULT NULL,
    PRIMARY KEY (`id`),
    KEY `index_on_acc_and_source_and_target_ws_id` (`account_id`,`source_workspace_id`, `target_workspace_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;'

    MigrationTemplates.execute!('create_table', {sql: create_table_sql, table_name: 'data_migration_mappings'})
  end

  def self.down
    alter_table_sql = 'DROP TABLE data_migration_mappings;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
