# frozen_string_literal: true
class AddLastDiscoveryDateToCmdbAppUsersAndCmdbAppInstallations < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql1 = 'ALTER TABLE cmdb_application_users ADD COLUMN last_discovery_date date'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql1)
    alter_table_sql2 = 'ALTER TABLE cmdb_application_installations ADD COLUMN last_discovery_date date'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql2)
  end

  def self.down
    alter_table_sql1 = 'ALTER TABLE cmdb_application_users DROP COLUMN last_discovery_date'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql1)
    alter_table_sql2 = 'ALTER TABLE cmdb_application_installations DROP COLUMN last_discovery_date'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql2)
  end
end
