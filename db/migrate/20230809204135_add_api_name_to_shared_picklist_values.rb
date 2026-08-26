class AddApiNameToSharedPicklistValues < ActiveRecord::Migration[5.2]
 shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_shared_picklist_values add column api_name varchar(512),
                                              add column created_by bigint(20),
                                              add column updated_by bigint(20),
                                              add unique index index_account_id_shareable_id_shareable_type_apiname (account_id, shareable_id, shareable_type, api_name);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_shared_picklist_values drop column api_name,
                                               drop column created_by,
                                               drop column updated_by,
                                               drop index index_account_id_shareable_id_shareable_type_apiname;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
