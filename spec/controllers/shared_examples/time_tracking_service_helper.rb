# frozen_string_literal: true

module TimeTrackingServiceHelper
  def tt_msp_time_entry_index(parent = nil, task = nil, agent = @account.agents.first)
    agent_id = agent.is_a?(Hash) ? agent[:user_id] : agent&.user_id
    { time_entries: [ { id: '_0-4', user_id: agent_id, workspace_id: 1, billable: false, is_deleted: false, timer_running: false, status: 1, work_type: 'IT', note: 'New Time Entry', parent_workable_id: parent&.display_id, parent_workable_type: parent&.class&.name, workable_id: task&.display_id, workable_type: task&.class&.name, executed_at: '2021-04-07T23:30:25Z', start_time: '2021-04-07T23:30:25Z', end_time: '2022-04-07T23:30:22Z', time_spent: 31535997, custom_fields: {}, ts_approval_id: nil } ], meta: { _links: { next: 'http://localhost:8095/api/_/time-tracking/channel/time-entries?page_size=30&next_token=Lbr2zerj3WHNDsZ6FwU9JXp5Cd7IykE1FJBQ4iclOIv', previous: 'http://localhost:8095/api/_/time-tracking/channel/time-entries?page_size=30&prev_token=Lbr2zerj3WHNDsZ6FwXod93nU9y509is4DWFZPHxn9J' }, has_more: true } }.to_json
  end

  def tt_msp_time_entry_show(parent = nil, task = nil, agent = @account.agents.first)
    agent_id = agent.is_a?(Hash) ? agent[:user_id] : agent&.user_id
    { time_entry: { id: '_0-4', user_id: agent_id, workspace_id: 1, billable: false, is_deleted: false, timer_running: false, status: 1, work_type: 'IT', note: 'New Time Entry', parent_workable_id: parent&.display_id, parent_workable_type: parent&.class&.name, workable_id: task&.display_id, workable_type: task&.class&.name, executed_at: '2021-04-07T23:30:25Z', start_time: '2021-04-07T23:30:25Z', end_time: '2022-04-07T23:30:22Z', time_spent: 31535997, custom_fields: {}, ts_approval_id: nil } }.to_json
  end

  def tt_itsm_time_entry_index(parent = nil, task = nil, agent = @account.agents.first, options = {})
    agent_id = agent.is_a?(Hash) ? agent[:user_id] : agent&.user_id
    { time_entries: [ { id: '_0-4', user_id: agent_id, workspace_id: 1, billable: options[:billable] || false, is_deleted: false, timer_running: options[:timer_running] || false, note: 'New Time Entry', parent_workable_id: parent&.display_id, parent_workable_type: parent&.class&.name, workable_id: task&.display_id, workable_type: task&.class&.name, executed_at: '2021-04-07T23:30:25Z', start_time: '2021-04-07T23:30:25Z', time_spent: options[:time_spent] || 31535997, custom_fields: {} } ], meta: { _links: { next: 'http://localhost:8095/api/_/time-tracking/channel/time-entries?page_size=30&next_token=Lbr2zerj3WHNDsZ6FwU9JXp5Cd7IykE1FJBQ4iclOIv', previous: 'http://localhost:8095/api/_/time-tracking/channel/time-entries?page_size=30&prev_token=Lbr2zerj3WHNDsZ6FwXod93nU9y509is4DWFZPHxn9J' }, has_more: true } }.to_json
  end

  def tt_itsm_time_entry_show(parent = nil, task = nil, agent = @account.agents.first)
    agent_id = agent.is_a?(Hash) ? agent[:user_id] : agent&.user_id
    { time_entry: { id: '_0-4', user_id: agent_id, workspace_id: 1, billable: false, is_deleted: false, timer_running: false, note: 'New Time Entry', parent_workable_id: parent&.display_id, parent_workable_type: parent&.class&.name, workable_id: task&.display_id, workable_type: task&.class&.name, executed_at: '2021-04-07T23:30:25Z', start_time: '2021-04-07T23:30:25Z', time_spent: 31535997, custom_fields: {} } }.to_json
  end

  def expected_msp_index_private_api(task = nil, agent = @account.agents.first)
    agent_id = agent.is_a?(Hash) ? agent[:user_id] : agent&.user_id
    op = { id: '_0-4', created_at: nil, updated_at: nil, timer_running: false, billable: false, time_spent: 31535997, start_time: '2021-04-07T23:30:25Z', end_time: '2022-04-07T23:30:22Z', work_type: 'IT', status: 1, executed_at: '2021-04-07T23:30:25Z', workspace_id: 1, note: 'New Time Entry', agent_id: agent_id, custom_fields: {}, it_task_id: task&.id, ts_approval_id: nil }
    { time_entries: [op] }.deep_stringify_keys
  end

  def expected_itsm_index_private_api(task = nil, agent = @account.agents.first)
    agent_id = agent.is_a?(Hash) ? agent[:user_id] : agent&.user_id
    op = { id: '_0-4', created_at: nil, updated_at: nil, timer_running: false, billable: false, time_spent: 31535997, start_time: '2021-04-07T23:30:25Z', executed_at: '2021-04-07T23:30:25Z', workspace_id: 1, note: 'New Time Entry', agent_id: agent_id, custom_fields: {}, it_task_id: task&.id }
    { time_entries: [op] }.deep_stringify_keys
  end

  def expected_msp_show_private_api(task = nil, agent = @account.agents.first)
    agent_id = agent.is_a?(Hash) ? agent[:user_id] : agent&.user_id
    task_hash = { human_display_id: task.human_display_id, title: task.title, owner_id: task.owner_id, id: task.display_id } if task
    op = { id: '_0-4', created_at: nil, updated_at: nil, timer_running: false, billable: false, time_spent: 31535997, start_time: '2021-04-07T23:30:25Z', end_time: '2022-04-07T23:30:22Z', work_type: 'IT', status: 1, executed_at: '2021-04-07T23:30:25Z', workspace_id: 1, note: 'New Time Entry', agent_id: agent_id, custom_fields: {}, it_task_id: task&.id, task_id: task&.display_id, ts_approval_id: nil }
    op[:task] = task_hash if task_hash
    { time_entry: op }.deep_stringify_keys
  end

  def expected_itsm_show_private_api(task = nil, agent = @account.agents.first)
    agent_id = agent.is_a?(Hash) ? agent[:user_id] : agent&.user_id
    task_hash = { human_display_id: task.human_display_id, title: task.title, owner_id: task.owner_id, id: task.display_id } if task
    op = { id: '_0-4', created_at: nil, updated_at: nil, timer_running: false, billable: false, time_spent: 31535997, start_time: '2021-04-07T23:30:25Z', executed_at: '2021-04-07T23:30:25Z', workspace_id: 1, note: 'New Time Entry', agent_id: agent_id, custom_fields: {}, it_task_id: task&.id, task_id: task&.display_id }
    op[:task] = task_hash if task_hash
    { time_entry: op }.deep_stringify_keys
  end

  def expected_msp_index_public_api(task = nil, agent = @account.agents.first)
    { time_entries: [{ id: '_0-4', created_at: nil, updated_at: nil, start_time: '2021-04-07T23:30:25Z', timer_running: false, billable: false, time_spent: '8759:59', executed_at: '2021-04-07T23:30:25Z', task_id: task&.display_id, workspace_id: 1, note: 'New Time Entry', agent_id: agent&.user_id, custom_fields: {}, end_time: '2022-04-07T23:30:22Z', work_type: 'IT', status: 1, ts_approval_id: nil } ] }.deep_stringify_keys
  end

  def expected_msp_show_public_api(task = nil, agent = @account.agents.first)
    { time_entry: { id: '_0-4', created_at: nil, updated_at: nil, start_time: '2021-04-07T23:30:25Z', timer_running: false, billable: false, time_spent: '8759:59', executed_at: '2021-04-07T23:30:25Z', task_id: task&.display_id, workspace_id: 1, note: 'New Time Entry', agent_id: agent&.user_id, custom_fields: {}, end_time: '2022-04-07T23:30:22Z', work_type: 'IT', status: 1, ts_approval_id: nil } }.deep_stringify_keys
  end

  def tt_msp_time_entry_req_payload(task = nil, agent = @account.agents.first)
    { end_time: '2025-03-26T19:46:38+05:00', work_type: 'IT', executed_at: '2025-03-26T19:46:38+05:00', timer_running: false, billable: true, time_spent: '30:00', note: 'sdvwv', task_id: task&.display_id, agent_id: agent&.user_id, custom_fields: {} }
  end

  def tt_itsm_time_entry_req_payload(task = nil, agent = @account.agents.first)
    { executed_at: '2025-03-26T19:46:38+05:00', timer_running: false, billable: true, time_spent: '30:00', note: 'sdvwv', task_id: task&.display_id, agent_id: agent&.user_id, custom_fields: {} }
  end

  # time entry form utils.
  def msp_form_response
    { time_tracking_form: { service_id: 961, organisation_id: '769828418668512320', product_name: 'freshservice', product_tenant_id: '1', name: 'timeentry', prefix: '_0', title: 'Time Entry', type: 'timeentry', description: nil, fields: [ { id: '854f2e3e-8375-4f8c-8e50-c55903e45a00', name: 'account_id', label: 'Account ID', type: 'BIG_NUMBER', position: 1, required: false, editable: true, visible: false, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: 'ad375f2f-26f9-4494-bd48-411ced11518f', name: 'user_id', label: 'User ID', type: 'BIG_NUMBER', position: 9, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: { is_default: 0 }, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '6ccecbf8-7371-4046-914d-41564306eff8', name: 'workable_id', label: 'Workable ID', type: 'BIG_NUMBER', position: 12, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: 'c12e7a32-0d33-4383-ac2a-0771cbd61e56', name: 'executed_at', label: 'Executed At', type: 'DATE_TIME', position: 13, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '9130adea-a4bc-4c86-b897-6eac2af92683', name: 'end_time', label: 'End Time', type: 'DATE_TIME', position: 14, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '29f0091a-4435-455a-a177-fd49ab127381', name: 'time_spent', label: 'Time Spent', type: 'BIG_NUMBER', position: 15, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '506132e5-6691-4840-b2a5-11aea92c0f48', name: 'work_type', label: 'Work Type', type: 'NUMBER', position: 11, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '52d11b4e-1573-4155-a0a6-20aea30a8dc8', name: 'billable', label: 'Billable', type: 'CHECKBOX', position: 10, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '096489e2-b790-47e8-aeb0-883f5e928eda', name: 'note', label: 'Note', type: 'PARAGRAPH', position: 16, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: false, searchable: true, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} } ], version: 3, deleted: false, validations: {}, tenant: '1', form_options: { field_limit_by_type: { custom_text: 15, custom_phone_number: 15, custom_dropdown: 15, custom_number: 15, custom_checkbox: 15, custom_paragraph: 10, custom_url: 15, custom_decimal: 10, custom_date: 10, custom_big_number: 15 } }, created_time: 1741853322424, updated_time: 1742281788895 } }.to_json
  end

  def msp_form_response_with_custom_fields
    { time_tracking_form: {service_id: 961, organisation_id: '769828418668512320', product_name: 'freshservice', product_tenant_id: '1', name: 'timeentry', prefix: '_0', title: 'Time Entry', type: 'timeentry', description: nil, fields: [{id: '854f2e3e-8375-4f8c-8e50-c55903e45a00', name: 'account_id', label: 'Account ID', type: 'BIG_NUMBER', position: 1, required: false, editable: true, visible: false, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: 'ad375f2f-26f9-4494-bd48-411ced11518f', name: 'user_id', label: 'User ID', type: 'BIG_NUMBER', position: 9, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: { is_default: 0 }, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '6ccecbf8-7371-4046-914d-41564306eff8', name: 'workable_id', label: 'Workable ID', type: 'BIG_NUMBER', position: 12, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: 'c12e7a32-0d33-4383-ac2a-0771cbd61e56', name: 'executed_at', label: 'Executed At', type: 'DATE_TIME', position: 13, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '9130adea-a4bc-4c86-b897-6eac2af92683', name: 'end_time', label: 'End Time', type: 'DATE_TIME', position: 14, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '29f0091a-4435-455a-a177-fd49ab127381', name: 'time_spent', label: 'Time Spent', type: 'BIG_NUMBER', position: 15, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '506132e5-6691-4840-b2a5-11aea92c0f48', name: 'work_type', label: 'Work Type', type: 'NUMBER', position: 11, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '52d11b4e-1573-4155-a0a6-20aea30a8dc8', name: 'billable', label: 'Billable', type: 'CHECKBOX', position: 10, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '096489e2-b790-47e8-aeb0-883f5e928eda', name: 'note', label: 'Note', type: 'PARAGRAPH', position: 16, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: false, searchable: true, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: 'c4f3a0b1-2d8e-4a5f-9b7c-6d0e1f2a3c5b', name: 'custom_text', label: 'Custom Text', type: 'custom_text', position: 17, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: false, searchable: true, has_dependents: false, parent_id: nil, choices: [], default: false, validations: {} }, { id: 'a0f3a0b1-2d8e-4a5f-9b7c-6d0e1f2a3c5b', name: 'custom_dropdown', label: 'Custom Drop Down', type: 'custom_dropdown', position: 18, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: false, searchable: true, has_dependents: false, parent_id: nil, choices: [ { id: '12345678', label: 'First Chouce' }, { id: '98765432', label: 'Second Choice' } ], default: false, validations: {} }, { id: 'a0f3a0b1-2d8e-4a5f-9b7c-s0m3th1n5', name: 'custom_dropdown_without_choices', label: 'Custom Drop Down without choices', type: 'custom_dropdown', position: 19, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: false, searchable: true, has_dependents: false, parent_id: nil, default: false, validations: {} } ], version: 3, deleted: false, validations: {}, tenant: '1', form_options: { field_limit_by_type: { custom_text: 15, custom_phone_number: 15, custom_dropdown: 15, custom_number: 15, custom_checkbox: 15, custom_paragraph: 10, custom_url: 15, custom_decimal: 10, custom_date: 10, custom_big_number: 15 } }, created_time: 1741853322424, updated_time: 1742281788895 } }.to_json
  end

  def esm_form_response
    { time_tracking_form: { service_id: 961, organisation_id: '769828418668512320', product_name: 'freshservice', product_tenant_id: '1', name: 'timeentry', prefix: '_0', title: 'Time Entry', type: 'timeentry', description: nil, fields: [ { id: '854f2e3e-8375-4f8c-8e50-c55903e45a00', name: 'account_id', label: 'Account ID', type: 'BIG_NUMBER', position: 1, required: false, editable: true, visible: false, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '854f2e3e-8375-4f8c-8e50-c55903e45a00', name: 'user_id', label: 'User ID', type: 'BIG_NUMBER', position: 10, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '52d11b4e-1573-4155-a0a6-20aea30a8dc8', name: 'billable', label: 'Billable', type: 'CHECKBOX', position: 11, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '6ccecbf8-7371-4046-914d-41564306eff8', name: 'workable_id', label: 'Workable ID', type: 'BIG_NUMBER', position: 13, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: 'c12e7a32-0d33-4383-ac2a-0771cbd61e56', name: 'executed_at', label: 'Started At', type: 'DATE_TIME', position: 14, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '29f0091a-4435-455a-a177-fd49ab127381', name: 'time_spent', label: 'Time Spent', type: 'BIG_NUMBER', position: 16, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: true, searchable: false, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }, { id: '096489e2-b790-47e8-aeb0-883f5e928eda', name: 'note', label: 'Note', type: 'PARAGRAPH', position: 15, required: false, editable: true, visible: true, deleted: false, link: nil, placeholder: nil, hint: nil, field_options: {}, filterable: false, searchable: true, has_dependents: false, parent_id: nil, choices: [], default: true, validations: {} }], version: 3, deleted: false, validations: {}, tenant: '1', form_options: { field_limit_by_type: { custom_text: 15, custom_phone_number: 15, custom_dropdown: 15, custom_number: 15, custom_checkbox: 15, custom_paragraph: 10, custom_url: 15, custom_decimal: 10, custom_date: 10, custom_big_number: 15 } }, created_time: 1741853322424, updated_time: 1742281788895 } }.to_json
  end

  def expected_form_fields_with_custom_fields
    %w[user_id task_id executed_at end_time time_spent work_type billable note custom_text custom_dropdown custom_dropdown_without_choices]
  end

  def expected_form_fields_without_custom_fields
    %w[user_id task_id executed_at end_time time_spent work_type billable note]
  end

  def translated_msp_form_response_with_custom_fields
    { time_tracking_form: { service_id: 961, organisation_id: '769828418668512320', product_name: 'freshservice', product_tenant_id: '1', name: 'timeentry', prefix: '_0', title: 'Time Entry', type: 'timeentry', fields: [{ id: 'a1b2c3d4-e5f6-7890-abcd-ef1234567890', name: 'translated_dropdown', label: 'Translated Dropdown', type: 1003, position: 20, required: false, editable: true, visible: true, deleted: false, choices: [{ id: '1', value: 'First Choice' }, { id: '2', value: 'Second Choice' }], default: false, validations: {} }], version: 3, deleted: false, validations: {}, tenant: '1', form_options: { field_limit_by_type: { custom_text: 15, custom_dropdown: 15 } }, created_time: 1741853322424, updated_time: 1742281788895 } }.to_json
  end

  def update_msp_def_params
    {
      time_sheet_field: [
        {id: '4a4447521127a1bb8c2c981ca506f91d400e', name: 'task_id', default: true, position: 1, deleted: false, required: false, visible: true, custom: false, placeholder: '', label: 'Task', type: 1003, fields: [], field_options: {}, column_name: nil, choices: [], editable: false, action: 'edit', parent_id: nil},
        {id: '3cfaf2fa01781597199e6c358d1d36abe261', name: 'user_id', default: true, position: 2, deleted: false, required: true, visible: true, custom: false, placeholder: '', label: 'Agent', type: 1003, fields: [], field_options: {}, column_name: nil, choices: [], editable: false, action: 'edit', parent_id: nil},
        {id: '2169f7e9c068dafa84505baf11f8fd4cf0ba', name: 'executed_at', default: true, position: 3, deleted: false, required: true, visible: true, custom: false, placeholder: '', label: 'Started at', type: 1018, fields: [], field_options: {}, column_name: nil, choices: [], editable: false, action: 'edit', parent_id: nil},
        {id: '2169f7e9c068dafa84505baf11f8fd4rf0ba', name: 'ended_at', default: true, position: 4, deleted: false, required: true, visible: true, custom: false, placeholder: '', label: 'Ended at', type: 1018, fields: [], field_options: {}, column_name: nil, choices: [], editable: false, action: 'edit', parent_id: nil},
        {id: 'a2378ad3df31f2aa086100c72e2d863d5f8c', name: 'time_spent', default: true, position: 5, deleted: false, required: true, visible: true, custom: false, placeholder: 'HH:MM', label: 'Time Spent', type: 1001, fields: [], field_options: {pdf: 'false', visible_in_portal: 'false', visible_in_public: false, required_for_create: 'false', required_for_closure: 'false'}, column_name: nil, choices: [], editable: false, action: 'edit', parent_id: nil},
        {id: '62b22844912d35909e6a1e73216e4ccb6b21', name: 'billable', default: true, position: 6, deleted: false, required: false, visible: true, custom: false, placeholder: '', label: 'Billable', type: 1006, fields: [], field_options: {}, column_name: nil, choices: [], editable: false, action: 'edit', parent_id: nil},
        {id: '047af60195a7855eb3c5208d811268a770fe', name: 'note', default: true, position: 7, deleted: false, required: false, visible: true, custom: false, placeholder: '', label: 'Note', type: 1008, fields: [], field_options: {}, column_name: nil, choices: [], editable: false, action: 'edit', parent_id: nil}
      ].to_json
    }
  end

  def tt_msp_empty_time_entry_count
    { count: 0, measure: 'EXACT' }.to_json
  end

  def tt_msp_valid_time_entry_count
    { count: 2, measure: 'EXACT' }.to_json
  end

  def tt_msp_valid_time_entry_meta
    { count: 2, measure: 'EXACT', total_time: 7200 }.to_json
  end

  # TT API Error constants.
  TT_ERRORS = [
    [:bad_request, 400],
    [:not_authorized, 401],
    [:access_denied, 403],
    [:not_found, 404],
    [:unprocessable_entity, 422],
    [:connection_error, 500]
  ]

  TT_ERROR_CODE_BY_STATUS = Hash[TT_ERRORS.map { |i| [i[1], i[0]] }]
end
