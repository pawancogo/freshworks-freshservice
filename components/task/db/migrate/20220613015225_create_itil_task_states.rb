class CreateItilTaskStates < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `itil_task_states` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `itil_task_id` bigint(20) NOT NULL,
      `ola_policy_id` bigint(20) DEFAULT NULL,
      `manual_ola` tinyint(1) DEFAULT NULL,
      `resolution_time_by_bhrs` int(11) DEFAULT 0,
      `resolution_time_updated_at` datetime DEFAULT NULL,
      `isescalated` tinyint(1) DEFAULT 0,
      `escalation_level` int(2) DEFAULT 0,
      `account_id` bigint(20) NOT NULL,
      PRIMARY KEY (`id`, `account_id`),
      UNIQUE KEY `index_task_states_on_account_id_and_task` (`account_id`, `itil_task_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
      PARTITION BY HASH(account_id) PARTITIONS 128;"
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'itil_task_states'
    })
  end

  def self.down
    sql_statement = 'DROP TABLE itil_task_states;'
    MigrationTemplates.execute!('alter_table', { sql: sql_statement })
  end
end