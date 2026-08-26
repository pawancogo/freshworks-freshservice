class UpdateCatalogCategoriesIndex < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE catalog_categories ADD UNIQUE INDEX index_catalog_categories_on_acc_ws_name(account_id, workspace_id, name(80));"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE catalog_categories DROP INDEX index_catalog_categories_on_account_workspace_name;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE catalog_categories ADD UNIQUE INDEX index_catalog_categories_on_account_workspace_name(account_id, workspace_id, name(50));"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE catalog_categories DROP INDEX index_catalog_categories_on_acc_ws_name;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
