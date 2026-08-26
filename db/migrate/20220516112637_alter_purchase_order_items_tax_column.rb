# frozen_string_literal: true
class AlterPurchaseOrderItemsTaxColumn < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_qry = "ALTER TABLE purchase_order_items MODIFY tax decimal(15,5) DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_qry)
  end
  
  def self.down
    alter_qry = "ALTER TABLE purchase_order_items MODIFY tax decimal(10,2) DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_qry)
  end
end
