class AlterCostInCmdbContractRenewalItemsAndCmdbContractRenewals < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_qry1 = "ALTER TABLE cmdb_contract_renewal_items MODIFY cost decimal(12,2) DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_qry1)
    alter_qry2 = "ALTER TABLE cmdb_contract_renewals MODIFY cost decimal(12,2) DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_qry2)
  end

  def self.down
    alter_qry1 = "ALTER TABLE cmdb_contract_renewal_items MODIFY cost decimal(10,2) DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_qry1)
    alter_qry2 = "ALTER TABLE cmdb_contract_renewals MODIFY cost decimal(10,2) DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_qry2)
  end
end
