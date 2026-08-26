class CreateWorkSchedules < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    create_table_sql = "CREATE TABLE `work_schedules` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) unsigned NOT NULL,
      `business_calendar_id` bigint(20) unsigned DEFAULT NULL,
      `name` varchar(255) DEFAULT NULL,
      `description` text,
      `is_default` tinyint(1) DEFAULT '0',
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8;"
    MigrationTemplates.execute!("create_table", {
      sql: create_table_sql,
      table_name: "work_schedules"
    })
    alter_table_sql = 'CREATE index index_work_schedules_on_account_id ON work_schedules (`account_id`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "DROP TABLE work_schedules;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
