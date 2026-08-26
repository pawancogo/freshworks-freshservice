class AddCfTextBlobInContactFieldData < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql_add_columns = "ALTER TABLE contact_field_data ADD COLUMN cf_text_blob JSON DEFAULT NULL, ADD COLUMN text_blob_ref JSON DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: sql_add_columns)
  end

  def self.down
    sql_add_columns = "ALTER TABLE contact_field_data DROP COLUMN cf_text_blob, DROP COLUMN text_blob_ref;"
    MigrationTemplates.execute!("alter_table", sql: sql_add_columns)
  end
end