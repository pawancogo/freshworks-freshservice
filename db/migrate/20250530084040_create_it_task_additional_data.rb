# frozen_string_literal: true
class CreateItTaskAdditionalData < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    create_table_sql = "CREATE TABLE `itil_task_additional_data` (
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `account_id` bigint(20) NOT NULL,
        `task_id` bigint(20) NOT NULL,
        `additional_data` json DEFAULT NULL,
        PRIMARY KEY (`id`, `account_id`),
        UNIQUE KEY `index_additional_data_on_account_id_and_task_id` (`account_id`, `task_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
      PARTITION BY HASH(account_id) PARTITIONS 128;"
      MigrationTemplates.execute!('create_table', {
        sql: create_table_sql,
        table_name: 'itil_task_additional_data'
      })
  end

  def self.down
    drop_table_sql = "DROP TABLE `itil_task_additional_data`;"
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
