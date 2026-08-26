class MakeNoteIdNullableInCatalogRequestedDocuments < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE catalog_requested_documents MODIFY note_id BIGINT NULL;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE catalog_requested_documents MODIFY note_id BIGINT NOT NULL;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end