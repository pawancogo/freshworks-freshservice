class AddRestrictedToDocumentTemplates < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql = "ALTER TABLE document_templates ADD COLUMN restricted boolean default false;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      puts "Error adding column restricted in document_templates: #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = "ALTER TABLE document_templates DROP COLUMN restricted;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      puts "Error while dropping column restricted in document_templates: #{e.message}"
    end
  end
end