class AddWorkspaceIdToCatalogCategoriesAndItems < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE catalog_categories ADD workspace_id INT(11) DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE catalog_categories ADD UNIQUE INDEX index_catalog_categories_on_account_workspace_name(account_id, workspace_id, name(50));"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE catalog_categories DROP INDEX index_catalog_categories_on_account_name;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE catalog_items ADD workspace_id INT(11) DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE catalog_categories DROP workspace_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE catalog_categories DROP INDEX index_catalog_categories_on_account_workspace_name;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE catalog_categories ADD UNIQUE INDEX index_catalog_categories_on_account_name(account_id, name(50));"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE catalog_items DROP workspace_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
