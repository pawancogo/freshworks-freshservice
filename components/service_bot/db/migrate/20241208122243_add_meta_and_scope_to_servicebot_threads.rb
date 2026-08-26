# frozen_string_literal: true
class AddMetaAndScopeToServicebotThreads < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql = "ALTER TABLE `servicebot_threads`
      ADD COLUMN `scope` tinyint,
      ADD COLUMN `meta` JSON,
      DROP INDEX `idx_servicebot_thread_acct_usr_thread`,
      ADD UNIQUE INDEX `idx_servicebot_thread_acct_usr_thread_scope` (`account_id`, `user_id`, `threadable_type`, `threadable_id`, `channel`, `scope`);"

    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = "ALTER TABLE `servicebot_threads`
      DROP INDEX `idx_servicebot_thread_acct_usr_thread_scope`,
      DROP COLUMN `scope`,
      DROP COLUMN `meta`,
      ADD UNIQUE INDEX `idx_servicebot_thread_acct_usr_thread` (`account_id`, `user_id`, `threadable_type`, `threadable_id`, `channel`);"

    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
