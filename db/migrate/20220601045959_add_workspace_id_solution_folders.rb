class AddWorkspaceIdSolutionFolders < ActiveRecord::Migration[5.2]
   shard :none

   def self.up
    sql_add_columns = "ALTER TABLE solution_folders ADD COLUMN workspace_id int(11) DEFAULT NULL"
    MigrationTemplates.execute!("alter_table", sql: sql_add_columns)

    alter_table_sql = "ALTER TABLE solution_folders ADD INDEX index_solution_folders_on_acc_workspace_id_cat_id(account_id, workspace_id, category_id);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
 end

 def self.down

   alter_table_sql = "ALTER TABLE solution_folders DROP INDEX index_solution_folders_on_acc_workspace_id_cat_id;"
   MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
   
   sql_delete_columns = "ALTER TABLE solution_folders DROP COLUMN workspace_id"
   MigrationTemplates.execute!("alter_table", sql: sql_delete_columns)
 end
end
