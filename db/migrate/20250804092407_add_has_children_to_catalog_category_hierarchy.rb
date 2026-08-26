class AddHasChildrenToCatalogCategoryHierarchy < ActiveRecord::Migration[6.1]
  shard :none
  
  def self.up
    begin
      sql_add_column = <<-SQL
        ALTER TABLE catalog_category_hierarchy
          DROP COLUMN sub_category_level,
          DROP COLUMN item_count,
          ADD COLUMN has_sub_category BOOLEAN DEFAULT FALSE NOT NULL;
      SQL
      MigrationTemplates.execute!('alter_table', sql: sql_add_column)
    rescue => e
      Rails.logger.error "Exception in adding column to catalog_category_hierarchy: #{e.message}"
    end
  end

  def self.down
    begin
      sql_remove_column = <<-SQL
        ALTER TABLE catalog_category_hierarchy
          ADD COLUMN sub_category_level TINYINT,
          ADD COLUMN item_count TINYINT,
          DROP COLUMN has_sub_category;
      SQL
      MigrationTemplates.execute!('alter_table', sql: sql_remove_column)
    rescue => e
      Rails.logger.error "Exception in removing column from catalog_category_hierarchy: #{e.message}"
    end
  end
end
