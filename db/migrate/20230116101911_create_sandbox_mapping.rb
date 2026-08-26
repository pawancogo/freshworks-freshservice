class CreateSandboxMapping < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `sandbox_mapping` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `mapper_key` varchar(255) DEFAULT NULL,
      `module_name` varchar(255) DEFAULT NULL,
      `sb_record_id` varchar(255) DEFAULT NULL,
      `prod_record_id` varchar(255) DEFAULT NULL,
      `sandbox_account_id` bigint(20) DEFAULT NULL,
      `account_id` bigint(20) NOT NULL,
      `workspace_id` int(11) DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`, `account_id`),
      UNIQUE KEY `index_sandbox_mapping_on_sb_record_id` (`sb_record_id`, `module_name`, `mapper_key`, `workspace_id`, `account_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
      PARTITION BY HASH(account_id) PARTITIONS 128;"
    MigrationTemplates.execute!('create_table', {
                                  sql: create_table_sql,
                                  table_name: 'sandbox_mapping'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE sandbox_mapping;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
