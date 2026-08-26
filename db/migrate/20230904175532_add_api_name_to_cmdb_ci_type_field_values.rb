class AddApiNameToCmdbCiTypeFieldValues < ActiveRecord::Migration[5.2]

  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE cmdb_ci_type_field_values add column api_name  varchar(255),
                                         add column created_by bigint(20),
                                         add column updated_by bigint(20),
                                         add unique index index_cmdb_ci_type_field_values_on_accid_apiname (account_id, api_name);"
     MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
     alter_table_sql = "ALTER TABLE cmdb_ci_type_field_values drop column api_name,
                                          drop column created_by,
                                          drop column updated_by,
                                          drop index index_cmdb_ci_type_field_values_on_accid_apiname;"
     MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
