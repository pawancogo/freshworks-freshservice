class AddIndexOnAccountAndStorageAppToCatalogRequestedDocuments < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_sql = 'ALTER TABLE catalog_requested_documents 
                   ADD INDEX index_requested_docs_on_account_id_and_storage_app_id (account_id, storage_app_id)'
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end

  def self.down
    alter_sql = 'ALTER TABLE catalog_requested_documents 
                   DROP INDEX index_requested_docs_on_account_id_and_storage_app_id'
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end
end

