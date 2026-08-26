# frozen_string_literal: true
class AddIndexToConfigSet < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE config_sets drop index index_config_sets_on_operation_type_name,
    add unique index index_config_sets_on_acc_ids_ws_operation_type_name(account_id, source_account_id, target_account_id, workspace_id, operation_type, name)"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE config_sets drop index index_config_sets_on_target_acc_ws_operation_type_name,
     add unique index_config_sets_on_acc_ids_ws_operation_type_name(account_id, workspace_id, operation_type, name) "
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
