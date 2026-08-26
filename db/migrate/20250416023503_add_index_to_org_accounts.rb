class AddIndexToOrgAccounts < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE org_accounts ADD INDEX idx_on_org_accounts_freshid_account_id(freshid_account_id);'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql, shards: 'global'})
  end

  def self.down
    alter_table_sql = 'ALTER TABLE org_accounts DROP INDEX idx_on_org_accounts_freshid_account_id;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql, shards: 'global'})
  end

end