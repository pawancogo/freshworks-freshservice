# frozen_string_literal: true

class AddPortalAccessModeToSolutionFolders < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE solution_folders
      ADD COLUMN portal_access_mode tinyint(4) DEFAULT 1,
      ADD INDEX index_solution_folders_on_portal_access_mode (account_id, portal_access_mode);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE solution_folders
      DROP INDEX index_solution_folders_on_portal_access_mode,
      DROP COLUMN portal_access_mode;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
