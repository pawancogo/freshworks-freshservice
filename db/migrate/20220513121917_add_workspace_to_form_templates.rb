class AddWorkspaceToFormTemplates < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE form_templates ADD workspace_id int(11) default NULL, DROP INDEX `index_form_templates_on_account_id_and_type_and_parent_template` , ADD UNIQUE INDEX `index_form_templates_on_accid&type&parenttemplate&name&ws_id`  (`account_id`, `template_type`, `parent_template_id`, `name`(255),  `workspace_id`) ;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE form_templates drop workspace_id, DROP INDEX `index_form_templates_on_accid&type&parenttemplate&name&ws_id`, ADD UNIQUE INDEX `index_form_templates_on_account_id_and_type_and_parent_template`  (`account_id`, `template_type`, `parent_template_id`, `name`(255)) ;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end