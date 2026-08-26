class CreateSandboxMapperData < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `sandbox_mapper_data` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `sb_job_id` bigint(20) NOT NULL,
      `sb_record_id` varchar(255) DEFAULT NULL,
      `prod_record_id` varchar(255) DEFAULT NULL,
      `mapper_key` varchar(255) DEFAULT NULL,
      `module_name` varchar(255) DEFAULT NULL,
      `account_id` bigint(20) NOT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_sandbox_mapper_data` (`sb_job_id`,`sb_record_id`, `module_name`, `mapper_key`, `account_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
                                  sql: create_table_sql,
                                  table_name: 'sandbox_mapper_data'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE sandbox_mapper_data;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
