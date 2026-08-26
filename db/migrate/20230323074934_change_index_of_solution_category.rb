class ChangeIndexOfSolutionCategory < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql = 'ALTER TABLE solution_categories DROP INDEX index_solution_categories_on_account_id_and_name, DROP INDEX index_solution_categories_on_account_id_and_workspace_id, ADD INDEX index_solution_categories_on_account_id_and_name(account_id, name), ADD UNIQUE INDEX index_sol_ctg_on_acc_and_ws_and_name (account_id, workspace_id, name);'
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      Rails.logger.debug "Exception occurred #{e.message}"
    end
  end

  def self.down
    begin
      alter_query = 'ALTER TABLE solution_categories DROP INDEX index_sol_ctg_on_acc_and_ws_and_name, DROP INDEX index_solution_categories_on_account_id_and_name, ADD UNIQUE INDEX index_solution_categories_on_account_id_and_name(account_id, name), ADD INDEX index_solution_categories_on_account_id_and_workspace_id(account_id, workspace_id);'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      Rails.logger.debug "Exception occurred #{e.message}"
    end
  end
end
