class AddWorkspaceIdToSandboxJobs < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE sandbox_jobs ADD workspace_id int(11),
    ADD INDEX index_sandbox_jobs_on_workspace_id_account_id (`workspace_id`, `account_id`),
    DROP INDEX index_sandbox_jobs_on_account_id;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE sandbox_jobs DROP workspace_id,
    DROP INDEX `index_sandbox_jobs_on_workspace_id_account_id`,
    ADD INDEX index_sandbox_jobs_on_account_id (`account_id`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

end
