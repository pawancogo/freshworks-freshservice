class AddPartitionToContractTables < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    %w(cmdb_contracts cmdb_contract_renewals).each do |table_name|
      alter_query = "ALTER TABLE #{table_name} DROP PRIMARY KEY, ADD PRIMARY KEY (id, account_id);"
      MigrationTemplates.execute!('alter_table', sql: alter_query)
      alter_query = "ALTER TABLE #{table_name} partition by hash(account_id) partitions 128;"
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    end
  end

  def self.down
    %w(cmdb_contracts cmdb_contract_renewals).each do |table_name|
      alter_query = "ALTER TABLE #{table_name} REMOVE PARTITIONING;"
      MigrationTemplates.execute!('alter_table', sql: alter_query)
      alter_query = "ALTER TABLE #{table_name} DROP PRIMARY KEY, ADD PRIMARY KEY (id);"
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    end
  end
end
