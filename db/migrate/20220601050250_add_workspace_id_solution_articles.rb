class AddWorkspaceIdSolutionArticles < ActiveRecord::Migration[5.2]
 shard :none

 def self.up
   sql_add_columns = "ALTER TABLE solution_articles ADD COLUMN workspace_id int(11) DEFAULT NULL"
   MigrationTemplates.execute!("alter_table", sql: sql_add_columns)

   alter_table_sql = "ALTER TABLE solution_articles ADD INDEX index_solution_articles_on_account_id_and_workspace_id(account_id, workspace_id)"
   MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
 end

 def self.down

   alter_table_sql = "ALTER TABLE solution_articles DROP INDEX index_solution_articles_on_account_id_and_workspace_id"
   MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
   
   sql_delete_columns = "ALTER TABLE solution_articles DROP COLUMN workspace_id"
   MigrationTemplates.execute!("alter_table", sql: sql_delete_columns)
 end
end
