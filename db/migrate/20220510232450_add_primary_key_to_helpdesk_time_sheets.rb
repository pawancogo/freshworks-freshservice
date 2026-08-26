class AddPrimaryKeyToHelpdeskTimeSheets < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql1 = 'ALTER TABLE helpdesk_time_sheets DROP PRIMARY KEY, ADD PRIMARY KEY (id, account_id)'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql1 })
    alter_table_sql2 = 'ALTER TABLE helpdesk_time_sheets PARTITION BY HASH(account_id) PARTITIONS 128'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql2 })
  end

  def self.down
    alter_table_sql1 = 'ALTER TABLE helpdesk_time_sheets REMOVE PARTITIONING'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql1 })
    alter_table_sql2 = 'ALTER TABLE helpdesk_time_sheets DROP PRIMARY KEY, ADD PRIMARY KEY (id)'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql2 })
  end
end
