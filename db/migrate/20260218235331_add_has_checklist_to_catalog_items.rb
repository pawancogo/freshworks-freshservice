class AddHasChecklistToCatalogItems < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_sql = "ALTER TABLE catalog_items
                   ADD COLUMN has_checklist tinyint(1) NOT NULL DEFAULT 0;"
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end

  def self.down
    alter_sql = "ALTER TABLE catalog_items
                   DROP COLUMN has_checklist;"
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end
end
