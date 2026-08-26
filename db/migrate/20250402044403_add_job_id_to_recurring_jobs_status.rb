class AddJobIdToRecurringJobsStatus < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE recurring_jobs_statuses ADD job_id varchar(50);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    index_update = 'ALTER TABLE recurring_jobs_statuses 
                     DROP INDEX index_on_account_id_workspace_id_job_type,
                     ADD UNIQUE index_on_account_workspace_job_type_job_id(`account_id`, `workspace_id`, `job_type`, `job_id`);'
    MigrationTemplates.execute!('alter_table', sql: index_update)
  end

  def self.down
    alter_table_sql = "ALTER TABLE recurring_jobs_statuses drop job_id;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    index_update = 'ALTER TABLE recurring_jobs_statuses 
                    DROP INDEX index_on_account_workspace_job_type_job_id,
                    ADD UNIQUE index_on_account_id_workspace_id_job_type(`account_id`, `workspace_id`, `job_type`);'
    MigrationTemplates.execute!('alter_table', sql: index_update)
  end
end

