# frozen_string_literal: true
class AddFreshidAccountIdToOrgAccounts < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE org_accounts ADD COLUMN freshid_account_id varchar(255) DEFAULT NULL'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql , shards: 'global'})
  end

  def self.down
    alter_table_sql = 'ALTER TABLE org_accounts DROP COLUMN freshid_account_id'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql, shards: 'global'})
  end
end
