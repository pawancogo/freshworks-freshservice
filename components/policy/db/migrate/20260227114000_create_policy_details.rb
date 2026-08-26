class CreatePolicyDetails < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = <<~SQL
      CREATE TABLE `policy_details` (
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `policy_id` bigint(20) NOT NULL,
        `condition_data` json DEFAULT NULL,
        `action_data` json DEFAULT NULL,
        `account_id` bigint(20) NOT NULL,
        `created_at` datetime NOT NULL,
        `updated_at` datetime NOT NULL,
        PRIMARY KEY (`id`, `account_id`),
        UNIQUE INDEX `index_policy_details_on_policy_id_account_id` (`account_id`, `policy_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        PARTITION BY HASH(account_id) PARTITIONS 128;
    SQL

    MigrationTemplates.execute!('create_table', sql: create_table_sql, table_name: 'policy_details')

  end

  def self.down
    alter_table_sql = 'DROP TABLE policy_details;'
    MigrationTemplates.execute!('alter_table', { sql: alter_table_sql })
  end
end

