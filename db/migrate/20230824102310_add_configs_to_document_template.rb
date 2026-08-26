class AddConfigsToDocumentTemplate < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE document_templates ADD configs json DEFAULT NULL;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE document_templates drop configs;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
