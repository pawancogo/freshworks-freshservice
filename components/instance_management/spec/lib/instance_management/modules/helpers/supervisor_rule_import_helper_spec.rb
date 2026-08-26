# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::Modules::Helpers::SupervisorRuleImportHelper do
  let(:helper) { Class.new { include InstanceManagement::Modules::Helpers::SupervisorRuleImportHelper }.new }
  let(:c_data) { { category_name: 'category', field_type: 'type', nested_rules: nested_rules } }
  let(:nested_rules) { [{ name: 'nested_rule', field_type: 'nested_type' }] }

  describe '#resolve_nested_fields' do
    context 'when category_name is present' do
      it 'resolves the category_name' do
        expect(helper).to receive(:resolve_component_field_name).with('category', 'type', :condition, true).and_return('resolved_category')
        expect(helper).to receive(:resolve_rule_components).with(nested_rules, true, :condition)
        helper.send(:resolve_nested_fields, c_data, :condition, true)
        expect(c_data[:category_name]).to eq('resolved_category')
      end
    end

    context 'when category_name is not present' do
      it 'does not attempt to resolve category_name' do
        c_data.delete(:category_name)
        expect(helper).to receive(:resolve_rule_components).with(nested_rules, true, :condition)
        expect(helper).not_to receive(:resolve_component_field_name)
        helper.send(:resolve_nested_fields, c_data, :condition, true)
      end
    end
  end

  describe '#resolve_value' do
    let(:field_name) { :dropdown }
    let(:entity_field) { true }

    context 'when field_value is present' do
      it 'resolves the field_value' do
        field_value = 'value'
        allow(helper).to receive(:resolve_value_from_api_name).with(field_value, field_name, entity_field).and_return('resolved_value')
        result = helper.send(:resolve_value, field_value, field_name, entity_field)
        expect(result).to eq('resolved_value')
      end

      it 'resolves the field_value and returns nil if resolver returns nil' do
        allow(helper).to receive(:resolve_value_from_api_name).with('invalid value', field_name, entity_field).and_return(nil)
        result = helper.send(:resolve_value, 'invalid value', field_name, entity_field)
        expect(result).to eq(nil)
      end

      it 'resolves for multiple field_value' do
        field_value = %w[choice1 choice2]
        allow(helper).to receive(:resolve_value_from_api_name).with('choice1', field_name, entity_field).and_return('resolved_value1')
        allow(helper).to receive(:resolve_value_from_api_name).with('choice2', field_name, entity_field).and_return('resolved_value2')
        result = helper.send(:resolve_value, field_value, field_name, entity_field)
        expect(result).to eq(%w[resolved_value1 resolved_value2])
      end
    end

    context 'when field_value is nil' do
      it 'returns nil' do
        field_value = nil
        result = helper.send(:resolve_value, field_value, field_name, entity_field)
        expect(result).to be_nil
      end
    end

    context 'when field_value is an empty string' do
      it 'returns an empty string' do
        field_value = ''
        result = helper.send(:resolve_value, field_value, field_name, entity_field)
        expect(result).to eq('')
      end
    end
  end

  describe '#resolve_value_from_api_name' do
    let(:account) { double('Account') }
    let(:workspace) { double('Workspace', api_name: 'workspace_api_name', display_id: 123) }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    let(:field_name) { :workspace_id }

    context 'when workspace is found by api_name' do
      it 'returns the display_id of the workspace' do
        allow(account).to receive_message_chain(:workspaces_from_cache, :find_by).with(api_name: 'workspace_api_name').and_return(workspace)
        result = helper.send(:resolve_value_from_api_name, 'workspace_api_name', field_name, false)
        expect(result).to eq(123)
      end
    end

    context 'when workspace is not found by api_name' do
      it 'returns the original field_value' do
        allow(account).to receive_message_chain(:workspaces_from_cache, :find_by).with(api_name: 'workspace_api_name').and_return(nil)
        result = helper.send(:resolve_value_from_api_name, 'workspace_api_name', field_name, false)
        expect(result).to eq('workspace_api_name')
      end
    end

    context 'when field_value is nil' do
      it 'returns nil' do
        allow(account).to receive_message_chain(:workspaces_from_cache, :find_by).with(api_name: nil).and_return(nil)
        result = helper.send(:resolve_value_from_api_name, nil, field_name, false)
        expect(result).to be_nil
      end
    end

    context 'when field_value is an empty string' do
      it 'returns an empty string' do
        allow(account).to receive_message_chain(:workspaces_from_cache, :find_by).with(api_name: '').and_return(nil)
        result = helper.send(:resolve_value_from_api_name, '', field_name, false)
        expect(result).to eq('')
      end
    end
  end

  describe '#resolve_value_from_api_name 2' do
    let(:field_name) { :some_field }
    let(:field_value) { 'some_value' }
    let(:field) { double('Field', name: field_name.to_s, api_name: "#{field_name.to_s}_api_name") }

    before do
      allow(helper).to receive(:workspace_config_migration?).and_return(workspace_config_migration)
      allow(helper).to receive(:fields_list).and_return([field])
      allow(helper).to receive(:ticket_type_value).and_return(ticket_type_val)
    end

    context 'when workspace_config_migration? is true and ticket_type_val is present' do
      let(:workspace_config_migration) { true }
      let(:ticket_type_val) { 'ticket_type_value' }

      it 'returns the ticket_type_val' do
        result = helper.send(:resolve_value_from_api_name, field_value, field_name, false)
        expect(result).to eq('ticket_type_value')
      end
    end

    context 'when workspace_config_migration? is true and ticket_type_val is not present' do
      let(:workspace_config_migration) { true }
      let(:ticket_type_val) { nil }

      it 'returns the original field_value' do
        result = helper.send(:resolve_value_from_api_name, field_value, field_name, false)
        expect(result).to eq(field_value)
      end
    end

    context 'when workspace_config_migration? is false' do
      let(:workspace_config_migration) { false }
      let(:ticket_type_val) { nil }

      it 'returns the original field_value' do
        result = helper.send(:resolve_value_from_api_name, field_value, field_name, false)
        expect(result).to eq(field_value)
      end
    end
  end

  describe '#ticket_type_value' do
    let(:field) { double('Field') }

    before do
      allow(field).to receive(:respond_to?).with(:empty?).and_return(false)
    end

    context 'when field is blank' do
      it 'returns nil' do
        expect(helper.send(:ticket_type_value, nil, 'field_value')).to be_nil
      end
    end

    context 'when field does not respond to ticket_type_field?' do
      it 'returns nil' do
        allow(field).to receive(:respond_to?).with(:ticket_type_field?).and_return(false)
        expect(helper.send(:ticket_type_value, field, 'field_value')).to be_nil
      end
    end

    context 'when field does not have ticket_type_field' do
      it 'returns nil' do
        allow(field).to receive(:respond_to?).with(:ticket_type_field?).and_return(true)
        allow(field).to receive(:ticket_type_field?).and_return(false)
        expect(helper.send(:ticket_type_value, field, 'field_value')).to be_nil
      end
    end

    context 'when field has ticket_type_field' do
      it 'resolves the ticket_type_val' do
        allow(field).to receive(:respond_to?).with(:ticket_type_field?).and_return(true)
        allow(field).to receive(:ticket_type_field?).and_return(true)
        allow(helper).to receive(:resolve_ticket_type_val).with('field_value').and_return('resolved_value')
        expect(helper.send(:ticket_type_value, field, 'field_value')).to eq('resolved_value')
      end
    end
  end

  describe '#resolve_field_value' do
    let(:field) { double('Field', name: 'field_name', api_name: "field_api_name") }
    let(:field_value) { 'field_value' }
    let(:resolved_value) { resolved_value_input }
    let(:picklist_value) { double('PicklistValue', display_id: 456) }

    context 'when ticket_type_value is present' do
      it 'returns the ticket_type_value' do
        allow(helper).to receive(:fields_list).and_return([field])
        allow(field).to receive(:picklist_values).and_return([picklist_value])
        allow(helper).to receive(:ticket_type_value).with(field, field_value).and_return('ticket_type_value')
        result = helper.send(:resolve_field_value, field_value, :field_api_name)
        expect(result).to eq('ticket_type_value')
      end
    end

    context 'when field is multi_select_field and resolved_value is an Integer' do
      let(:multi_select_field) { true }
      let(:resolved_value_input) { 123 }

      it 'returns the display_id of the picklist value' do
        field = double('Field', name: 'field_name', api_name: "field_api_name", field_type: 'custom_lookup', multi_select_field?: true, picklist_values: [picklist_value])
        allow(helper).to receive(:fields_list).and_return([field])
        allow(helper).to receive(:ticket_type_value).with(field, field_value).and_return(nil)
        allow(helper).to receive(:field_data_source).with(field).and_return(nil)
        allow(helper).to receive(:resolve).with(:TicketPicklistConfiguration, field_value).and_return(resolved_value_input)
        allow(field.picklist_values).to receive(:find).with(resolved_value_input).and_return(picklist_value)
        result = helper.resolve_field_value(field_value, 'field_api_name')
        expect(result).to eq(456)
      end

      it 'returns nil if picklist value not present' do
        field = double('Field', name: 'field_name', api_name: "field_api_name", field_type: 'custom_lookup', multi_select_field?: true, picklist_values: [picklist_value])
        allow(helper).to receive(:fields_list).and_return([field])
        allow(helper).to receive(:ticket_type_value).with(field, field_value).and_return(nil)
        allow(helper).to receive(:field_data_source).with(field).and_return(nil)
        allow(helper).to receive(:resolve).with(:TicketPicklistConfiguration, field_value).and_return(resolved_value_input)
        allow(field.picklist_values).to receive(:find).with(resolved_value_input).and_return(nil)
        result = helper.resolve_field_value(field_value, 'field_api_name')
        expect(result).to be_nil
      end

      it 'returns the display_id of the picklist value' do
        field = double('Field', name: 'field_name', api_name: "field_api_name", field_type: 'custom_lookup', multi_select_field?: false, picklist_values: [picklist_value])
        allow(helper).to receive(:fields_list).and_return([field])
        allow(helper).to receive(:ticket_type_value).with(field, field_value).and_return(nil)
        allow(helper).to receive(:field_data_source).with(field).and_return(nil)
        allow(helper).to receive(:resolve).with(:TicketPicklistConfiguration, field_value).and_return(resolved_value_input)
        result = helper.resolve_field_value(field_value, 'field_api_name')
        expect(result).to eq(resolved_value_input)
      end
    end
  end

  describe '#resolve_ticket_type_val' do
    context 'when workspace_config_migration? is true' do
      before do
        allow(helper).to receive(:workspace_config_migration?).and_return(true)
      end

      it 'returns the field_value if field_value is in ticket_types' do
        allow(Workspace).to receive_message_chain(:current, :ticket_types_from_cache, :collect).and_return(['valid_value'])
        result = helper.send(:resolve_ticket_type_val, 'valid_value')
        expect(result).to eq('valid_value')
      end

      it 'returns the first ticket_type if field_value is not in ticket_types' do
        allow(Workspace).to receive_message_chain(:current, :ticket_types_from_cache, :collect).and_return(['first_value'])
        result = helper.send(:resolve_ticket_type_val, 'invalid_value')
        expect(result).to eq('first_value')
      end
    end

    context 'when workspace_config_migration? is false' do
      before do
        allow(helper).to receive(:workspace_config_migration?).and_return(false)
      end

      it 'returns the original field_value' do
        result = helper.send(:resolve_ticket_type_val, 'field_value')
        expect(result).to eq('field_value')
      end
    end
  end

  describe '#resolve_component_field_name' do
    let(:field_name) { 'some_field' }
    let(:field_type) { 'custom_field' }
    let(:data_kind) { :condition }
    let(:entity_field) { true }
    let(:field_id) { 'field_id' }
    let(:field) { double('Field', id: field_id, name: field_name) }

    before do
      allow(helper).to receive(:fields_list).and_return([field])
      allow(helper).to receive(:resolve).with(any_args).and_return(field_id)
    end

    context 'when field_id is blank' do
      let(:field_id) { nil }

      it 'returns the original field_name' do
        result = helper.send(:resolve_component_field_name, field_name, field_type, data_kind, entity_field)
        expect(result).to eq(field_name)
      end
    end

    context 'when field is blank' do
      it 'returns the same field name' do
        allow(helper).to receive(:fields_list).and_return([])
        result = helper.send(:resolve_component_field_name, field_name, field_type, data_kind, entity_field)
        expect(result).to eq(field_name)
      end
    end

    context 'when field_id is present' do
      it 'returns the resolved field name' do
        result = helper.send(:resolve_component_field_name, field_name, field_type, data_kind, entity_field)
        expect(result).to eq(field_name)
      end
    end
  end

  describe '#resolve_source_value' do
    let(:field_value) { 'source_api_name' }
    let(:source) { double('Source', api_name: field_value, choice_id: 123) }

    before do
      allow(Account).to receive_message_chain(:current, :ticket_sources_from_cache).and_return([source])
    end

    context 'when the source is found' do
      it 'returns the choice_id of the source' do
        result = helper.send(:resolve_source_value, field_value)
        expect(result).to eq(123)
      end
    end

    context 'when the source is not found' do
      it 'returns the original field_value' do
        result = helper.send(:resolve_source_value, 'unknown_api_name_2024')
        expect(result).to eq('unknown_api_name_2024')
      end
    end
  end

  describe '#resolve_status_value' do
    let(:status) { double('Status', api_name: 'open', status_id: 1) }

    before do
      allow(Account).to receive_message_chain(:current, :ticket_statuses).and_return([status])
    end

    context 'when the status is found' do
      it 'returns the status_id of the status' do
        result = helper.send(:resolve_status_value, 'open')
        expect(result).to eq(1)
      end
    end

    context 'when the status is not found' do
      it 'returns the original field_value' do
        result = helper.send(:resolve_status_value, 'closed')
        expect(result).to eq('closed')
      end
    end
  end

  describe '#resolve_hours_since_custom_status' do
    let(:condition) { { status_id: 'open' } }
    let(:status) { double('Status', api_name: 'open', status_id: 1) }

    before do
      allow(Account).to receive_message_chain(:current, :ticket_statuses).and_return([status])
    end

    context 'when the status is found' do
      it 'resolves the status_id to the correct value' do
        helper.send(:resolve_hours_since_custom_status, condition)
        expect(condition[:status_id]).to eq(1)
      end
    end

    context 'when the status is not found' do
      let(:condition) { { status_id: 'closed' } }

      it 'keeps the original status_id' do
        helper.send(:resolve_hours_since_custom_status, condition)
        expect(condition[:status_id]).to eq('closed')
      end
    end
  end

  describe '#resolve_add_task' do
    let(:c_data) { { workspace_id: 'workspace_1', group_belongs: 'group_1' } }

    before do
      allow(helper).to receive(:resolve_value).with('workspace_1', :workspace_id, false).and_return('resolved_workspace_1')
      allow(helper).to receive(:resolve_value).with('group_1', :group_id, false).and_return('resolved_group_1')
      allow(helper).to receive(:resolve_value).with(nil, :user_id, false).and_return(nil)
    end

    context 'when workspace_id is present' do
      it 'resolves workspace_id correctly' do
        helper.send(:resolve_add_task, c_data)
        expect(c_data[:workspace_id]).to eq('resolved_workspace_1')
      end
    end

    context 'when group_belongs is not in GROUP_DEFAULT_VALUE' do
      it 'resolves group_belongs correctly' do
        helper.send(:resolve_add_task, c_data)
        expect(c_data[:group_belongs]).to eq('resolved_group_1')
      end
    end

    context 'when group_belongs is in GROUP_DEFAULT_VALUE' do
      before do
        stub_const('GROUP_DEFAULT_VALUE', ['group_1'])
      end

      it 'does not resolve group_belongs' do
        helper.send(:resolve_add_task, { workspace_id: 'workspace_1', group_belongs: 'group_1' })
        expect(c_data[:group_belongs]).to eq('group_1')
      end
    end
  end

  describe '#resolve_add_task 2' do
    let(:c_data) { { custom_field: 'custom_value' } }

    before do
      allow(helper).to receive(:resolve_task_custom_fields).with('custom_value').and_return('resolved_custom_value')
    end

    context 'when custom_field is present and not in GROUP_DEFAULT_VALUE' do
      it 'resolves custom_field correctly' do
        helper.send(:resolve_add_task, c_data)
        expect(c_data[:custom_field]).to eq('resolved_custom_value')
      end
    end

    context 'when custom_field is in GROUP_DEFAULT_VALUE' do
      before do
        stub_const('GROUP_DEFAULT_VALUE', ['custom_value'])
      end

      it 'does not resolve custom_field' do
        helper.send(:resolve_add_task, { custom_field: 'custom_value' })
        expect(c_data[:custom_field]).to eq('custom_value')
      end
    end
  end

  describe '#resolve_send_email_to_requester' do
    context 'when email_from is blank' do
      let(:c_data) { { email_from: '' } }

      it 'does not change email_from' do
        helper.send(:resolve_send_email_to_requester, c_data)
        expect(c_data[:email_from]).to eq('')
      end
    end

    context 'when email_from is present' do
      let(:c_data) { { email_from: 'user_1' } }

      before do
        allow(helper).to receive(:resolve_value).with('user_1', :user_id, false).and_return('resolved_user_1')
      end

      it 'resolves email_from correctly' do
        helper.send(:resolve_send_email_to_requester, c_data)
        expect(c_data[:email_from]).to eq('resolved_user_1')
      end
    end
  end

  describe '#resolve_send_email_to_agent' do
    context 'when email_from is present and not in GROUP_DEFAULT_VALUE' do
      let(:c_data) { { email_from: 'user_1' } }

      before do
        allow(helper).to receive(:resolve_value).with('user_1', :user_id, false).and_return('resolved_user_1')
      end

      it 'resolves email_from correctly' do
        helper.send(:resolve_send_email_to_agent, c_data)
        expect(c_data[:email_from]).to eq('resolved_user_1')
      end
    end

    context 'when email_from is in GROUP_DEFAULT_VALUE' do
      it 'does not resolve email_from' do
        c_data = { email_from: '--' }
        helper.send(:resolve_send_email_to_agent, c_data)
        expect(c_data[:email_from]).to eq('--')
      end
    end

    context 'when email_to is present and not in GROUP_DEFAULT_VALUE' do
      let(:c_data) { { email_to: 'user_2' } }

      before do
        allow(helper).to receive(:resolve_value).with('user_2', :user_id, false).and_return('resolved_user_2')
      end

      it 'resolves email_to correctly' do
        helper.send(:resolve_send_email_to_agent, c_data)
        expect(c_data[:email_to]).to eq('resolved_user_2')
      end
    end

    context 'when email_to is in GROUP_DEFAULT_VALUE' do
      it 'does not resolve email_to' do
        c_data = { email_to: '--' }
        helper.send(:resolve_send_email_to_agent, c_data)
        expect(c_data[:email_to]).to eq('--')
      end
    end

    context 'when email_from is not present' do
      it 'does not change email_from' do
        allow(helper).to receive(:resolve_value).with('user_2', :user_id, false).and_return('resolved_user_2')

        helper.send(:resolve_send_email_to_agent, { email_to: 'user_2' })
        expect(c_data).not_to have_key(:email_from)
      end
    end

    context 'when email_to is not present' do
      it 'does not change email_to' do
        allow(helper).to receive(:resolve_value).with('user_1', :user_id, false).and_return('resolved_user_1')

        helper.send(:resolve_send_email_to_agent, { email_from: 'user_1' })
        expect(c_data).not_to have_key(:email_to)
      end
    end
  end

  describe '#resolve_send_email_to_group' do
    context 'when email_from is present and not in GROUP_DEFAULT_VALUE' do
      let(:c_data) { { email_from: 'user_1' } }

      before do
        allow(helper).to receive(:resolve_value).with('user_1', :user_id, false).and_return('resolved_user_1')
      end

      it 'resolves email_from correctly' do
        helper.send(:resolve_send_email_to_group, c_data)
        expect(c_data[:email_from]).to eq('resolved_user_1')
      end
    end

    context 'when email_from is in GROUP_DEFAULT_VALUE' do
      it 'does not resolve email_from' do
        c_data = { email_from: '--' }
        helper.send(:resolve_send_email_to_group, c_data)
        expect(c_data[:email_from]).to eq('--')
      end
    end

    context 'when email_to is present and not in GROUP_DEFAULT_VALUE' do
      before do
        allow(helper).to receive(:resolve_value).with('group_1', :group_id, false).and_return('resolved_group_1')
      end

      it 'resolves email_to correctly' do
        c_data = { email_to: 'group_1' }
        helper.send(:resolve_send_email_to_group, c_data)
        expect(c_data[:email_to]).to eq('resolved_group_1')
      end
    end

    context 'when email_to is in GROUP_DEFAULT_VALUE' do
      it 'does not resolve email_to' do
        c_data = { email_to: '0' }
        helper.send(:resolve_send_email_to_group, c_data)
        expect(c_data[:email_to]).to eq('0')
      end
    end

    context 'when email_from is not present' do
      it 'does not change email_from' do
        allow(helper).to receive(:resolve_value).with('group_1', :group_id, false).and_return('resolved_group_1')
        c_data = { email_to: 'group_1' }
        helper.send(:resolve_send_email_to_group, c_data)
        expect(c_data).not_to have_key(:email_from)
      end
    end

    context 'when email_to is not present' do
      it 'does not change email_to' do
        allow(helper).to receive(:resolve_value).with('user_1', :user_id, false).and_return('resolved_user_1')
        c_data = { email_from: 'user_1' }
        helper.send(:resolve_send_email_to_group, c_data)
        expect(c_data).not_to have_key(:email_to)
      end
    end
  end

  describe '#resolve_task_custom_fields' do
    let(:task_form_mod) { 'task_form_mod' }
    let(:field) { double('Field', api_name: 'custom_field', custom: true, name: 'Custom Field', field_type: :custom_dropdown, choices: [double('Choice', api_name: 'choice_1', id: 1)]) }
    let(:task_custom_fields_hash) { { 'custom_field' => field }.with_indifferent_access }
    let(:comp_hash) { { 'custom_field' => 'choice_1' } }

    before do
      allow(Task::TaskFormHelper).to receive(:task_form_fields).with(Account.current, 'parent_entity').and_return([field])
      allow(helper).to receive(:module_name).and_return('task_module')
      allow(helper).to receive(:parent_entity).and_return('parent_entity')
    end

    it 'resolves custom fields correctly' do
      result = helper.send(:resolve_task_custom_fields, comp_hash)
      expect(result).to eq({ 'Custom Field': 1 })
    end

    it 'returns empty if no custom field' do
      field = double('Field', api_name: 'task_field_1', custom: false, name: 'Task Field 1', field_type: :text)
      allow(Task::TaskFormHelper).to receive(:task_form_fields).with(Account.current, 'parent_entity').and_return([field])
      result = helper.send(:resolve_task_custom_fields, comp_hash)
      expect(result).to eq({})
    end

    context 'when field is not custom_dropdown' do
      let(:field) { double('Field', api_name: 'custom_field', custom: true, name: 'Custom Field', field_type: 'text') }
      let(:comp_hash) { { 'custom_field' => 'text_value' } }

      it 'returns the field value as is' do
        result = helper.send(:resolve_task_custom_fields, comp_hash)
        expect(result).to eq({ 'Custom Field': 'text_value' })
      end
    end

    context 'when field is not found' do
      let(:comp_hash) { { 'non_existent_field' => 'value' } }

      it 'does not include the field in the result' do
        result = helper.send(:resolve_task_custom_fields, comp_hash)
        expect(result).to be_empty
      end
    end
  end
end
