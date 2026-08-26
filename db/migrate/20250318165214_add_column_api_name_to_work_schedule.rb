class AddColumnApiNameToWorkSchedule < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE work_schedules add column api_name  varchar(255),
                                                  add column created_by bigint(20),
                                                  add column updated_by bigint(20),
                                                  add unique index index_work_schedule_on_accid_apiname (account_id, api_name);"
     MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
     alter_table_sql = "ALTER TABLE work_schedules drop column api_name,
                                                    drop column created_by,
                                                    drop column updated_by,
                                                    drop index index_work_schedule_on_accid_apiname;"
     MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
