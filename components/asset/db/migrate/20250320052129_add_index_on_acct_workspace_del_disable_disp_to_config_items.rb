class AddIndexOnAcctWorkspaceDelDisableDispToConfigItems < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE cmdb_config_items ADD INDEX idx_ci_items_on_acnt_id_wrkspace_id_del_disable_disp_desc (`account_id`, `workspace_id`, `deleted`, `disabled`, `display_id` desc);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE cmdb_config_items DROP INDEX idx_ci_items_on_acnt_id_wrkspace_id_del_disable_disp_desc;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end