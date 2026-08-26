# frozen_string_literal: true
class AddCountColumnsToCmdbApplications < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE cmdb_applications ADD COLUMN contract_value DECIMAL(12,2) DEFAULT NULL, ADD COLUMN installations_count INT(11) DEFAULT 0, ADD COLUMN users_count INT(11) DEFAULT 0, ADD INDEX index_cmdb_applications_on_account_id_created_at (`account_id`, `created_at`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE cmdb_applications DROP COLUMN contract_value, DROP COLUMN installations_count, DROP COLUMN users_count, DROP INDEX index_cmdb_applications_on_account_id_created_at;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
