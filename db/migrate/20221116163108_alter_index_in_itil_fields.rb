class AlterIndexInItilFields < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_custom_form_fields ADD UNIQUE KEY `index_itil_custom_form_fields_on_account_id_and_name_and_type_ws` (`account_id`, `type`, `name`, `workspace_id`), DROP INDEX `index_itil_custom_form_fields_on_account_id_and_name_and_type`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_custom_form_fields DROP INDEX `index_itil_custom_form_fields_on_account_id_and_name_and_type_ws`, ADD UNIQUE KEY `index_itil_custom_form_fields_on_account_id_and_name_and_type` (`account_id`, `type`, `name`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
