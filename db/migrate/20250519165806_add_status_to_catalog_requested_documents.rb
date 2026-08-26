class AddStatusToCatalogRequestedDocuments < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_column_sql = 'ALTER TABLE catalog_requested_documents ADD COLUMN status tinyint(1) UNSIGNED DEFAULT 0'
    MigrationTemplates.execute!('alter_table', sql: create_column_sql)
  end

  def self.down
    drop_column_sql = 'ALTER TABLE catalog_requested_documents DROP COLUMN status'
    MigrationTemplates.execute!('alter_table', sql: drop_column_sql)
  end
end
