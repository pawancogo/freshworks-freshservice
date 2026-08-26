class AddRestrictedToRequestedDocument < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    begin
      alter_table_sql = "ALTER TABLE catalog_requested_documents ADD COLUMN restricted boolean default false;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      puts "Error adding column restricted in catalog_requested_documents: #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = "ALTER TABLE catalog_requested_documents DROP COLUMN restricted;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      puts "Error while dropping column restricted in catalog_requested_documents: #{e.message}"
    end
  end
end
