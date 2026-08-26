class AddReadOptimizedIndexesToCatalogCategoriesHierarchy < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    begin
      sql_add_indexes = <<-SQL
        ALTER TABLE catalog_categories
          ADD INDEX idx_cc_acc_depth_ws_gp (account_id, ancestry_depth, workspace_id, global_position),
          ADD INDEX idx_cc_acc_depth_ws_name (account_id, ancestry_depth, workspace_id, name),
          ADD INDEX idx_cc_acc_vis_ws_ancestry (account_id, visibility, workspace_id, ancestry);
      SQL
      MigrationTemplates.execute!('alter_table', sql: sql_add_indexes)
    rescue => e
      Rails.logger.error "Exception in adding indexes: #{e.message}"
    end
  end

  def self.down
    begin
      sql_remove_indexes = <<-SQL
        ALTER TABLE catalog_categories
          DROP INDEX idx_cc_acc_depth_ws_gp,
          DROP INDEX idx_cc_acc_depth_ws_name,
          DROP INDEX idx_cc_acc_vis_ws_ancestry;
      SQL
      MigrationTemplates.execute!('alter_table', sql: sql_remove_indexes)
    rescue => e
      Rails.logger.error "Exception in removing indexes: #{e.message}"
    end
  end
end