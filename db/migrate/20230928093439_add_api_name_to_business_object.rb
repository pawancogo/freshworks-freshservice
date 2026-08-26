class AddApiNameToBusinessObject < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_business_objects add column api_name varchar(255),
                                         add column created_by bigint(20),
                                         add unique index index_itil_business_objects_on_accid_wsid_apiname (account_id, workspace_id, api_name);"
     MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
     alter_table_sql = "ALTER TABLE itil_business_objects drop column api_name,
                                          drop column created_by,
                                          drop index index_itil_business_objects_on_accid_wsid_apiname;"
     MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
