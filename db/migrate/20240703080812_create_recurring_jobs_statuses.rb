# frozen_string_literal: true
class CreateRecurringJobsStatuses < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `recurring_jobs_statuses` (
    `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
    `account_id` bigint(20) NOT NULL,
    `workspace_id` INTEGER(11) DEFAULT NULL,
    `job_type` tinyint(4) NOT NULL,
    `status` tinyint(4) NOT NULL,
    `created_at` datetime,
    `updated_at` datetime,
    PRIMARY KEY (`id`,`account_id`),
    UNIQUE KEY `index_on_account_id_workspace_id_job_type` (`account_id`, `workspace_id`, `job_type`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
    PARTITION BY HASH(account_id) PARTITIONS 128;"
    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'recurring_jobs_statuses' })
  end

  def self.down
    alter_table_sql = 'DROP TABLE recurring_jobs_statuses;'
    MigrationTemplates.execute!('alter_table', { sql: alter_table_sql })
  end
end
