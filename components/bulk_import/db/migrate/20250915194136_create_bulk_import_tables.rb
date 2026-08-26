class CreateBulkImportTables < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do |shard_name|
      puts "Start #{shard_name}"
      begin
        drop_table_sql = "DROP TABLE `bulk_import_jobs`;"
        MigrationTemplates.execute!("alter_table", { sql: drop_table_sql })
      rescue => e
        puts "Table bulk_import_jobs not found #{shard_name}"
      end

      begin
        MigrationTemplates.execute!('create_table', { sql: bulk_import_jobs_table, table_name: 'bulk_import_jobs', shards: [shard_name] })
      rescue => e
        puts "Table bulk_import_jobs exists #{shard_name}"
      end

      begin
        drop_table_sql = "DROP TABLE `bulk_import_job_records`;"
        MigrationTemplates.execute!("alter_table", { sql: drop_table_sql })
      rescue => e
        puts "Table bulk_import_job_records not found #{shard_name}"
      end

      begin
        MigrationTemplates.execute!('create_table', { sql: bulk_import_job_records_table, table_name: 'bulk_import_job_records', shards: [shard_name] })
      rescue => e
        puts "Table bulk_import_job_records exists #{shard_name}"
      end

      puts "End #{shard_name}"
    end
  end

  def self.down
    drop_jobs_sql = 'DROP TABLE `bulk_import_jobs`;'
    MigrationTemplates.execute!('alter_table', { sql: drop_jobs_sql })

    drop_records_sql = 'DROP TABLE `bulk_import_job_records`;'
    MigrationTemplates.execute!('alter_table', { sql: drop_records_sql })
  end

  def self.bulk_import_jobs_table
    "CREATE TABLE `bulk_import_jobs` (
          `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
          `job_id` varchar(255) NOT NULL,
          `account_id` bigint(20) NOT NULL,
          `entity_type` int(11) NOT NULL,
          `status` tinyint(4) NOT NULL DEFAULT 1,
          `total_records` int(11) NOT NULL DEFAULT 0,
          `processed_records` int(11) NOT NULL DEFAULT 0,
          `failed_records` int(11) NOT NULL DEFAULT 0,
          `successful_records` int(11) NOT NULL DEFAULT 0,
          `created_at` datetime NOT NULL,
          `updated_at` datetime NOT NULL,
          `completed_at` datetime DEFAULT NULL,
          PRIMARY KEY (`id`, `account_id`),
          UNIQUE KEY `index_bulk_import_jobs_job_id_account_id` (`account_id`, `job_id`)
          ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
          PARTITION BY HASH(account_id) PARTITIONS 128;"
  end

  def self.bulk_import_job_records_table
    "CREATE TABLE `bulk_import_job_records` (
          `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
          `job_id` varchar(255) NOT NULL,
          `account_id` bigint(20) unsigned NOT NULL,
          `record_index` int(11) NOT NULL,
          `status` tinyint(4) DEFAULT NULL,
          `created_entity_id` bigint(20) DEFAULT NULL,
          `created_entity_type` int(11) DEFAULT NULL,
          `error_code` int(11) DEFAULT NULL,
          `error_message` text DEFAULT NULL,
          `error_details` JSON DEFAULT NULL,
          `created_at` datetime NOT NULL,
          `updated_at` datetime NULL,
          PRIMARY KEY (`id`, `account_id`),
          UNIQUE KEY `index_bulk_import_job_records_unique` (`account_id`, `job_id`, `record_index`),
          KEY `index_bulk_import_job_records_job_id_account_id_status` (`account_id`, `job_id`, `status`)
          ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
          PARTITION BY HASH(account_id) PARTITIONS 128;"
  end
end



