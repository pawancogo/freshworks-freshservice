class AddBusinessCalendarToUsers < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE users ADD COLUMN business_calendar_id bigint(20);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE users DROP COLUMN business_calendar_id"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
