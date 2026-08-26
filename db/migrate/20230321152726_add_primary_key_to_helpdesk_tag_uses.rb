class AddPrimaryKeyToHelpdeskTagUses < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql1 = 'ALTER TABLE helpdesk_tag_uses DROP PRIMARY KEY, ADD PRIMARY KEY (id, account_id)'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql1 })
    alter_table_sql2 = 'ALTER TABLE helpdesk_tag_uses PARTITION BY HASH(account_id) PARTITIONS 128'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql2 })
  end

  def self.down
    alter_table_sql1 = 'ALTER TABLE helpdesk_tag_uses REMOVE PARTITIONING'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql1 })
    alter_table_sql2 = 'ALTER TABLE helpdesk_tag_uses DROP PRIMARY KEY, ADD PRIMARY KEY (id)'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql2 })
  end
end
