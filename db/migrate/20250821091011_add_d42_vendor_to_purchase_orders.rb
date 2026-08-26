# frozen_string_literal: true
class AddD42VendorToPurchaseOrders < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE purchase_orders
      ADD COLUMN d42_vendor_id BIGINT UNSIGNED NULL,
      ADD INDEX index_purchase_orders_on_account_id_and_d42_vendor_id (account_id, d42_vendor_id),
      MODIFY COLUMN vendor_id BIGINT NULL;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end

  def self.down
    # First, handle any NULL vendor_id values before making column NOT NULL
    MigrationTemplates.execute!("alter_table", {
      sql: "UPDATE purchase_orders SET vendor_id = 0 WHERE vendor_id IS NULL;"
    })

    # Drop index first in separate statement
    drop_index_sql = "DROP INDEX index_purchase_orders_on_account_id_and_d42_vendor_id ON purchase_orders;"
    MigrationTemplates.execute!("alter_table", { sql: drop_index_sql })

    # Then modify table structure
    alter_table_sql = "ALTER TABLE purchase_orders
      DROP COLUMN d42_vendor_id,
      MODIFY COLUMN vendor_id BIGINT UNSIGNED NOT NULL DEFAULT 0;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
