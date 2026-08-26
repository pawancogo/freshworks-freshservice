class AddAncestryToSolutionFolders < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    create_column_sql = "ALTER TABLE solution_folders ADD COLUMN ancestry varchar(600) collate 'utf8mb4_bin' DEFAULT NULL;"
    MigrationTemplates.execute!('alter_table', sql: create_column_sql)

    create_index_sql = "CREATE INDEX index_solution_folders_on_account_id_and_ancestry ON solution_folders (account_id, ancestry);"
    MigrationTemplates.execute!('alter_table', sql: create_index_sql)
  end
  
  def self.down
    drop_index_sql = "DROP INDEX index_solution_folders_on_account_id_and_ancestry ON solution_folders;"
    MigrationTemplates.execute!('alter_table', sql: drop_index_sql)

    drop_column_sql = 'ALTER TABLE solution_folders DROP COLUMN ancestry;'
    MigrationTemplates.execute!('alter_table', sql: drop_column_sql)
  end
end
