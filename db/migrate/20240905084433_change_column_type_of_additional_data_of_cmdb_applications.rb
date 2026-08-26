class ChangeColumnTypeOfAdditionalDataOfCmdbApplications < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE cmdb_applications MODIFY additional_data MEDIUMTEXT;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE cmdb_applications MODIFY additional_data TEXT;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
