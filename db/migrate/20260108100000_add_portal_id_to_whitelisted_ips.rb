# frozen_string_literal: true
class AddPortalIdToWhitelistedIps < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE whitelisted_ips
      ADD COLUMN portal_id bigint(20) unsigned DEFAULT NULL,
      ADD INDEX index_whitelisted_ips_on_account_id_and_portal_id (account_id, portal_id);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE whitelisted_ips
      DROP INDEX index_whitelisted_ips_on_account_id_and_portal_id,
      DROP COLUMN portal_id;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
