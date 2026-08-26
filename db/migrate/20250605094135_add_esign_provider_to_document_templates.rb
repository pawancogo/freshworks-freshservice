class AddEsignProviderToDocumentTemplates < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_column_sql = 'ALTER TABLE document_templates ADD COLUMN esign_app_id bigint(20) UNSIGNED'
    MigrationTemplates.execute!('alter_table', sql: create_column_sql)
  end

  def self.down
    drop_column_sql = 'ALTER TABLE document_templates DROP COLUMN esign_app_id'
    MigrationTemplates.execute!('alter_table', sql: drop_column_sql)
  end
end
