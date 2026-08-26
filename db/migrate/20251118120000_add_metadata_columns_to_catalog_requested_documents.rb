class AddMetadataColumnsToCatalogRequestedDocuments < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_sql = <<-SQL
      ALTER TABLE catalog_requested_documents
        ADD COLUMN generated_at datetime DEFAULT NULL,
        ADD COLUMN signed_at datetime DEFAULT NULL,
        ADD COLUMN owner_id bigint DEFAULT NULL,
        ADD COLUMN group_id bigint DEFAULT NULL,
        ADD COLUMN workspace_id bigint DEFAULT NULL
    SQL
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end

  def self.down
    alter_sql = <<-SQL
      ALTER TABLE catalog_requested_documents
        DROP COLUMN workspace_id,
        DROP COLUMN group_id,
        DROP COLUMN owner_id,
        DROP COLUMN signed_at,
        DROP COLUMN generated_at
    SQL
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end
end

