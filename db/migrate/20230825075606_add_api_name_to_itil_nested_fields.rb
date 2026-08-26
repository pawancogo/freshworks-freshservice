# frozen_string_literal: true

class AddApiNameToItilNestedFields < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_nested_fields add column api_name  varchar(512),
                                              add column created_by bigint(20),
                                              add column updated_by bigint(20),
                                              add unique index index_itil_nested_fields_on_acc_module_type_ws_apiname (account_id, module_type, workspace_id, api_name);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_nested_fields drop column api_name,
                                               drop column created_by,
                                               drop column updated_by,
                                               drop index index_itil_nested_fields_on_acc_module_type_ws_apiname;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
