class AddGlobalPositionToCatalogCategories < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql = "ALTER TABLE catalog_categories ADD COLUMN global_position INTEGER NOT NULL DEFAULT 0;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      puts "Error adding column global_position in catalog_categories: #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = "ALTER TABLE catalog_categories DROP COLUMN global_position;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      puts "Error while dropping column global_position in catalog_categories: #{e.message}"
    end
  end
end
