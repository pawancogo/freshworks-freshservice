# frozen_string_literal: true
class AddDevice42IdToCmdbApplications < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = 'ALTER TABLE cmdb_applications ADD COLUMN device42_id VARCHAR(255) DEFAULT NULL, ADD UNIQUE index_cmdb_applications_on_account_id_and_device42_id(`account_id`, `device42_id`)'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE cmdb_applications DROP INDEX index_cmdb_applications_on_account_id_and_device42_id, DROP COLUMN device42_id'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
