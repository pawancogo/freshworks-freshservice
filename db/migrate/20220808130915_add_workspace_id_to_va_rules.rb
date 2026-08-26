class AddWorkspaceIdToVaRules < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE va_rules ADD workspace_id int(11),
    ADD INDEX index_va_rules_on_acc_id_rule_type_ws_id_position (`account_id`, `rule_type`, `workspace_id`, `position`),
    DROP INDEX index_va_rules_on_account_id_and_rule_type_and_position;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE va_rules drop workspace_id, DROP INDEX `index_va_rules_on_acc_id_rule_type_ws_id_position`,
    ADD INDEX index_va_rules_on_account_id_and_rule_type_and_position (`account_id`, `rule_type`, `position`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
