class AddDefaultWorkspaceToSearchModels < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE cmdb_config_items ALTER COLUMN workspace_id SET DEFAULT 2"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE cmdb_applications ALTER COLUMN workspace_id SET DEFAULT 2"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE cmdb_contracts ALTER COLUMN workspace_id SET DEFAULT 2"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE purchase_orders ALTER COLUMN workspace_id SET DEFAULT 2"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE helpdesk_tag_uses ALTER COLUMN workspace_id SET DEFAULT 2"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE catalog_categories ALTER COLUMN workspace_id SET DEFAULT 2"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE catalog_items ALTER COLUMN workspace_id SET DEFAULT 2"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE solution_categories ALTER COLUMN workspace_id SET DEFAULT 2"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE solution_folders ALTER COLUMN workspace_id SET DEFAULT 2"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE solution_articles ALTER COLUMN workspace_id SET DEFAULT 2"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE cmdb_config_items ALTER COLUMN workspace_id SET DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE cmdb_applications ALTER COLUMN workspace_id SET DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE cmdb_contracts ALTER COLUMN workspace_id SET DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE purchase_orders ALTER COLUMN workspace_id SET DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE helpdesk_tag_uses ALTER COLUMN workspace_id SET DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE catalog_categories ALTER COLUMN workspace_id SET DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE catalog_items ALTER COLUMN workspace_id SET DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE solution_categories ALTER COLUMN workspace_id SET DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE solution_folders ALTER COLUMN workspace_id SET DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)

    alter_table_sql = "ALTER TABLE solution_articles ALTER COLUMN workspace_id SET DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
