# frozen_string_literal: true
class AddIndexNameOnPurchaseOrders < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE purchase_orders ADD index index_purchase_orders_on_account_id_name (`account_id`,`name`(150));'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)

  end

  def self.down
    alter_table_sql = 'ALTER TABLE purchase_orders DROP index index_purchase_orders_on_account_id_name;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
