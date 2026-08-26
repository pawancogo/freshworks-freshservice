class AddChecklistColumnsToCatalogTables < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_sql = "ALTER TABLE catalog_requested_items
                   ADD COLUMN checklist_id VARCHAR(255) DEFAULT NULL,
                   ADD COLUMN checklist_status TINYINT DEFAULT 0;"
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end

  def self.down
    alter_sql = "ALTER TABLE catalog_requested_items
                   DROP COLUMN checklist_status,
                   DROP COLUMN checklist_id;"
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end
end
