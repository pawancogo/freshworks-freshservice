class AddPartitionsToHelpdeskTags < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE helpdesk_tags DROP PRIMARY KEY, ADD PRIMARY KEY (id, account_id)'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})

    alter_table_sql = 'ALTER TABLE helpdesk_tags PARTITION BY HASH(account_id) PARTITIONS 128'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end

  def self.down
    alter_table_sql = 'ALTER TABLE helpdesk_tags REMOVE PARTITIONING'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})

    alter_table_sql = 'ALTER TABLE helpdesk_tags DROP PRIMARY KEY, ADD PRIMARY KEY (id)'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
