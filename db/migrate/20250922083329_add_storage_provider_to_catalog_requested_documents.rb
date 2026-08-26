class AddStorageProviderToCatalogRequestedDocuments < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_sql = 'ALTER TABLE catalog_requested_documents 
                   ADD COLUMN storage_app_id bigint(20), 
                   ADD COLUMN storage_status tinyint(2) DEFAULT NULL'
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end

  def self.down
    alter_sql = 'ALTER TABLE catalog_requested_documents 
                   DROP COLUMN storage_status, 
                   DROP COLUMN storage_app_id'
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end
end
