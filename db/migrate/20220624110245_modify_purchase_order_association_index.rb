class ModifyPurchaseOrderAssociationIndex < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE purchase_order_associations
    ADD UNIQUE INDEX index_po_associations_on_account_id_module_id_item_id_and_po_id (`account_id`, `module_id`, `item_id`, `purchase_order_id`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE purchase_order_associations
    DROP INDEX index_po_associations_on_account_id_module_id_item_id_and_po_id;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
