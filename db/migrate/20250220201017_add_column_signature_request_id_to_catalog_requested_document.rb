class AddColumnSignatureRequestIdToCatalogRequestedDocument < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql_add_columns = "ALTER TABLE catalog_requested_documents ADD COLUMN signature_request_id varchar(255) DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: sql_add_columns)
  end

  def self.down
    sql_add_columns = "ALTER TABLE catalog_requested_documents DROP COLUMN signature_request_id"
    MigrationTemplates.execute!("alter_table", sql: sql_add_columns)
  end
end
