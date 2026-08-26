class CreateIndexForSpamWatcher < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql =  "ALTER TABLE spam_watchers ADD INDEX index_spam_watchers_on_account_user_id_user_type (account_id, user_id, user_type)"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql =  "DROP INDEX index_spam_watchers_on_account_user_id_user_type ON spam_watchers"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end