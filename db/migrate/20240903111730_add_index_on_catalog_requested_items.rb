class AddIndexOnCatalogRequestedItems < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    alter_table_sql = "alter table catalog_requested_items add index index_catalog_requested_items_acc_id_item_id_created_at(account_id, item_id, created_at);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE catalog_requested_items DROP INDEX index_catalog_requested_items_acc_id_item_id_created_at;'
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
