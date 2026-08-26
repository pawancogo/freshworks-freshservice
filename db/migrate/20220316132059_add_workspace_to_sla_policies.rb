class AddWorkspaceToSlaPolicies < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE sla_policies ADD workspace_id int(11), ADD UNIQUE KEY `index_on_acc_id&policy_type&parent_entity&name&ws_id` (`account_id`,`policy_type`,`parent_entity`,`name`,`workspace_id`), DROP INDEX `index_on_account_id_and_policy_type_and_parent_entity_and_name`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE sla_policies drop workspace_id, DROP INDEX `index_on_acc_id&policy_type&parent_entity&name&ws_id`, ADD UNIQUE KEY `index_on_account_id_and_policy_type_and_parent_entity_and_name` (`account_id`,`policy_type`,`parent_entity`,`name`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
