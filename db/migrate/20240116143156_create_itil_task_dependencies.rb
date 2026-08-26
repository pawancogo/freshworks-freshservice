class CreateItilTaskDependencies < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = 'CREATE TABLE `itil_task_dependencies` (
    `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
    `account_id` bigint(20) NOT NULL,
    `taskable_id` bigint(20) NOT NULL,
    `taskable_type` varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
    `dependency_type` tinyint DEFAULT 0,
    `created_at` datetime DEFAULT NULL,
    `updated_at` datetime DEFAULT NULL,
    PRIMARY KEY (`id`),
    KEY `index_on_acc_and_taskable_id` (`account_id`,`taskable_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;'
    MigrationTemplates.execute!('create_table', {sql: create_table_sql, table_name: 'itil_task_dependencies'})
  end

  def self.down
    alter_table_sql = 'DROP TABLE itil_task_dependencies;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
