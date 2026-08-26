class AlterWfFilters < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE wf_filters ADD workspace_id int(11),
    ADD INDEX wf_filters_on_account_id_type_ws (`account_id`, `type`, `workspace_id`),
    DROP INDEX wf_filters_on_account_id_type;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE wf_filters drop workspace_id, DROP INDEX `wf_filters_on_account_id_type_ws`,
    ADD INDEX wf_filters_on_account_id_type (`account_id`, `type`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
