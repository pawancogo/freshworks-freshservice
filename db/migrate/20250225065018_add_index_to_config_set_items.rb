class AddIndexToConfigSetItems < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = 'ALTER TABLE config_set_items ADD INDEX idx_acc_config_depen_module_workspace (account_id, config_set_id, dependency, module_type(32), workspace_api_name(32));'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'ALTER TABLE config_set_items DROP INDEX idx_acc_config_depen_module_workspace;'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end