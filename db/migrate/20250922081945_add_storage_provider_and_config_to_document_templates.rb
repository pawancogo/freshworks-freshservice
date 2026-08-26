class AddStorageProviderAndConfigToDocumentTemplates < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_sql = 'ALTER TABLE document_templates 
                   ADD COLUMN storage_app_id bigint(20), 
                   ADD COLUMN storage_config JSON, 
                   ADD INDEX index_doc_templates_on_account_id_and_storage_app_id (account_id, storage_app_id)'
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end

  def self.down
    alter_sql = 'ALTER TABLE document_templates 
                   DROP INDEX index_doc_templates_on_account_id_and_storage_app_id, 
                   DROP COLUMN storage_config, 
                   DROP COLUMN storage_app_id'
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end
end
