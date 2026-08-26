class AddPartitionsToImTables < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql1 = 'ALTER TABLE config_set_items PARTITION BY HASH(account_id) PARTITIONS 128'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql1})

    alter_table_sql2 = 'ALTER TABLE instance_configurations PARTITION BY HASH(account_id) PARTITIONS 128'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql2})

    alter_table_sql3 = 'ALTER TABLE instance_configuration_dependencies PARTITION BY HASH(account_id) PARTITIONS 128'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql3})
  end

  def self.down
    alter_table_sql1 = 'ALTER TABLE config_set_items REMOVE PARTITIONING'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql1 })

    alter_table_sql2 = 'ALTER TABLE instance_configurations REMOVE PARTITIONING'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql2 })


    alter_table_sql3 = 'ALTER TABLE instance_configuration_dependencies REMOVE PARTITIONING'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql3 })

  end
end
