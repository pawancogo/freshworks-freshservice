class AlterNestedPcrFields < ActiveRecord::Migration[5.2]
  shard :none

  def self.up    
    alter_table_sql = "ALTER TABLE itil_nested_fields MODIFY COLUMN workspace_id int(11) DEFAULT 2, DROP INDEX index_itil_nested_fields_on_account_module_type_name, ADD UNIQUE KEY index_itil_nested_fields_on_acc_module_type_ws_name (account_id, module_type, workspace_id, name);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_nested_fields MODIFY COLUMN workspace_id int(11) DEFAULT NULL, DROP INDEX index_itil_nested_fields_on_acc_module_type_ws_name, ADD UNIQUE KEY index_itil_nested_fields_on_account_module_type_name (account_id, module_type, name);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
