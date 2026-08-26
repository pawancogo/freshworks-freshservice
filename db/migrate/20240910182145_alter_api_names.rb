class AlterApiNames < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    group_table_sql = "ALTER TABLE `groups` ADD UNIQUE INDEX index_groups_on_accid_type_ws_apiname (`account_id`, `type`, `workspace_id`, `api_name`),
    DROP INDEX index_groups_on_accid_apiname;"
    MigrationTemplates.execute!('alter_table', sql: group_table_sql)

    ticket_fields_table_sql = "ALTER TABLE helpdesk_ticket_fields ADD UNIQUE INDEX index_helpdesk_ticket_fields_on_account_id_api_name_ws (`account_id`, `workspace_id`, `api_name`),
    DROP INDEX index_helpdesk_ticket_fields_on_account_id_api_name_ws;"
    MigrationTemplates.execute!('alter_table', sql: ticket_fields_table_sql)

    itil_cf_table_sql = "ALTER TABLE itil_custom_form_fields ADD UNIQUE INDEX index_itil_custom_form_fields_on_accid_apiname_type_ws (`account_id`, `type`, `workspace_id`, `api_name`),
    DROP INDEX index_itil_custom_form_fields_on_accid_apiname_type_ws;"
    MigrationTemplates.execute!('alter_table', sql: itil_cf_table_sql)

    itil_nested_field_table_sql = "ALTER TABLE itil_nested_fields ADD UNIQUE INDEX index_itil_nested_fields_on_acc_module_ws_apiname (`account_id`, `module_type`, `workspace_id`, `api_name`);"
    MigrationTemplates.execute!('alter_table', sql: itil_nested_field_table_sql)

    itil_picklist_values_table_sql = "ALTER TABLE itil_picklist_values ADD UNIQUE INDEX itil_picklist_values_on_accid_pickable_apiname (`account_id`, `pickable_type`, `pickable_id`, `api_name`),
    DROP INDEX itil_picklist_values_on_accid_apiname_displayid;"
    MigrationTemplates.execute!('alter_table', sql: itil_picklist_values_table_sql)

    itil_statuses_table_sql = "ALTER TABLE itil_statuses ADD UNIQUE INDEX index_itil_statuses_on_accid_apiname_customtype (`account_id`, `custom_field_type`, `api_name`),
    DROP INDEX index_itil_statuses_on_accid_apiname_customtype;"
    MigrationTemplates.execute!('alter_table', sql: itil_statuses_table_sql)

    state_flows_table_sql = "ALTER TABLE state_flows ADD UNIQUE INDEX index_state_flows_name_unique_ws_api_name (`account_id`, `workspace_id`, `status`, `condition_data_value`, `api_name`);"
    MigrationTemplates.execute!('alter_table', sql: state_flows_table_sql)
  end

  def self.down
    group_table_sql = "ALTER TABLE `groups` DROP INDEX index_groups_on_accid_type_ws_apiname,
    ADD UNIQUE INDEX index_groups_on_accid_apiname (`account_id`, `workspace_id`, `api_name`);"
    MigrationTemplates.execute!('alter_table', sql: group_table_sql)

    ticket_fields_table_sql = "ALTER TABLE helpdesk_ticket_fields DROP INDEX index_helpdesk_ticket_fields_on_account_id_api_name_ws,
    ADD UNIQUE INDEX index_helpdesk_ticket_fields_on_account_id_api_name_ws (`account_id`, `api_name`, `workspace_id`);"
    MigrationTemplates.execute!('alter_table', sql: ticket_fields_table_sql)

    itil_cf_table_sql = "ALTER TABLE itil_custom_form_fields DROP INDEX index_itil_custom_form_fields_on_accid_apiname_type_ws,
    ADD UNIQUE INDEX index_itil_custom_form_fields_on_accid_apiname_type_ws (`account_id`, `type`, `api_name`, `workspace_id`);"
    MigrationTemplates.execute!('alter_table', sql: itil_cf_table_sql)

    itil_nested_field_table_sql = "ALTER TABLE itil_nested_fields DROP INDEX index_itil_nested_fields_on_acc_module_ws_apiname;"
    MigrationTemplates.execute!('alter_table', sql: itil_nested_field_table_sql)

    itil_picklist_values_table_sql = "ALTER TABLE itil_picklist_values DROP INDEX itil_picklist_values_on_accid_pickable_apiname,
    ADD UNIQUE INDEX itil_picklist_values_on_accid_apiname_displayid (`account_id`, `api_name`, `display_id`);"
    MigrationTemplates.execute!('alter_table', sql: itil_picklist_values_table_sql)

    itil_statuses_table_sql = "ALTER TABLE itil_statuses DROP INDEX index_itil_statuses_on_accid_apiname_customtype,
    ADD UNIQUE INDEX index_itil_statuses_on_accid_apiname_customtype (`account_id`, `api_name`, `custom_field_type`);"
    MigrationTemplates.execute!('alter_table', sql: itil_statuses_table_sql)

    state_flows_table_sql = "ALTER TABLE state_flows DROP INDEX index_state_flows_name_unique_ws_api_name;"
    MigrationTemplates.execute!('alter_table', sql: state_flows_table_sql)
  end
end
