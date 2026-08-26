# frozen_string_literal: true
require 'spec_helper'
include SupervisorRuleTestHelper # rubocop:disable Cop/CopDisableFinder, Style/MixinUsage

RSpec.describe InstanceManagement::Modules::Helpers::SupervisorRuleExportHelper do

  let(:helper_class) { Class.new { include InstanceManagement::Modules::Helpers::SupervisorRuleExportHelper } }
  let(:instance) { helper_class.new }

  describe '#transform_field_to_api_name' do
    context 'when field is found by name' do
      it 'returns the correct dependency' do
        field = convert_to_ticket_obj(TICKET_FIELDS[20])

        allow(instance).to receive(:fields_list).and_return([field])
        allow(instance).to receive(:construct_dependency).with(field, 'this_is_test_1', :TicketFieldConfiguration).and_return('test_field_transformed')

        expect(instance.transform_field_to_api_name('this_is_test_1', 'custom_text', :condition)).to eq('test_field_transformed')
      end
    end

    context 'when field is found by prefered_col_name' do
      it 'returns the correct dependency' do
        field = convert_to_ticket_obj(TICKET_FIELDS[29])

        allow(instance).to receive(:fields_list).and_return([field])
        allow(instance).to receive(:construct_dependency).with(field, 'mstf_02', :TicketFieldConfiguration).and_return('transformed_test_field')

        expect(instance.transform_field_to_api_name('mstf_02', 'custom_multi_select_dropdown', :condition)).to eq('transformed_test_field')
      end
    end

    context 'when field is not found' do
      it 'returns nil' do
        allow(instance).to receive(:fields_list).and_return([])
        allow(instance).to receive(:construct_dependency).with(nil, 'missing_field', :TicketFieldConfiguration).and_return('missing_field')

        expect(instance.transform_field_to_api_name('missing_field', 'custom_field', :condition)).to eq('missing_field')
      end
    end

    context 'when field_type is in CUSTOM_FIELD_FOR_COL_NAME' do
      it 'uses prefered_col_name to find the field' do
        field = convert_to_ticket_obj(TICKET_FIELDS[30])

        allow(instance).to receive(:fields_list).and_return([field])
        allow(instance).to receive(:construct_dependency).with(field, 'lf_bigint_01', :TicketFieldConfiguration).and_return('lf_dropdown_lookup')

        expect(instance.transform_field_to_api_name('lf_bigint_01', 'custom_lookup', :condition)).to eq('lf_dropdown_lookup')
      end

      it 'uses name column to find the field' do
        field = convert_to_ticket_obj(TICKET_FIELDS[30])

        allow(instance).to receive(:fields_list).and_return([field])
        allow(instance).to receive(:construct_dependency).with(field, 'lf_dropdown_lookup_1', :TicketFieldConfiguration).and_return('lf_dropdown_lookup')

        expect(instance.transform_field_to_api_name('lf_dropdown_lookup_1', 'custom_lookup', :action)).to eq('lf_dropdown_lookup')
      end
    end

    context 'when field_type is not in CUSTOM_FIELD_FOR_COL_NAME' do
      it 'uses name to find the field' do
        field = convert_to_ticket_obj(TICKET_FIELDS[11])

        allow(instance).to receive(:fields_list).and_return([field])
        allow(instance).to receive(:construct_dependency).with(field, 'priority', :TicketFieldConfiguration).and_return('priority_api_name')

        expect(instance.transform_field_to_api_name('priority', 'text', :action)).to eq('priority_api_name')
      end
    end
  end

  describe '#should_use_name?' do
    it 'returns true for non-custom fields' do
      expect(instance.should_use_name?('text', :condition)).to be true
    end

    it 'returns false for custom field : custom_multi_select_dropdown' do
      expect(instance.should_use_name?('custom_multi_select_dropdown', :condition)).to be false
    end

    it 'returns false for custom field : custom_multi_lookup' do
      expect(instance.should_use_name?('custom_multi_lookup', :condition)).to be false
    end

    it 'returns false for custom lookup fields with condition data kind' do
      expect(instance.should_use_name?('custom_lookup', :condition)).to be false
    end

    it 'returns true for custom lookup fields with action data kind' do
      expect(instance.should_use_name?('custom_lookup', :action)).to be true
    end
  end

  describe '#transform_task_custom_fields' do
    context 'when custom field is found and is a custom_dropdown' do
      it 'transforms the custom field correctly' do
        choices = [double('PicklistChoice', id: 1, api_name: 'choice_1_api_name'), double('PicklistChoice', id: 2, api_name: 'choice_2_api_name')]
        field = double('TicketField', name: 'field1', api_name: 'field1', field_type: :custom_dropdown, choices: choices, value: 1)
        allow(instance).to receive(:fetch_task_custom_fields).and_return({ 'field1' => field })
        allow(instance).to receive(:construct_dependency).with(field).and_return(nil)

        result = instance.transform_task_custom_fields({'field1' => 1})
        expect(result).to eq({ field1: 'choice_1_api_name'})
      end
    end

    context 'when custom field is found and is not a custom_dropdown' do
      it 'transforms the custom field correctly' do
        field = double('TicketField', name: 'field1', api_name: 'field1', field_type: :custom_text, value: 'sample value')
        allow(instance).to receive(:fetch_task_custom_fields).and_return({ 'field1' => field })
        allow(instance).to receive(:construct_dependency).with(field).and_return(nil)

        result = instance.transform_task_custom_fields({'field1' => 'sample value'})
        expect(result).to eq({ field1: 'sample value'})
      end
    end

    context 'when custom field is not found' do
      it 'raises an error' do
        allow(instance).to receive(:fetch_task_custom_fields).and_return({})

        expect { instance.transform_task_custom_fields('missing_field' => 1) }.to raise_error('Dependency task field not found: missing_field')
      end
    end

    context 'when custom field choice is not found' do
      it 'returns the original field value' do
        field = double('TicketField', name: 'field1', api_name: 'field1', field_type: :custom_dropdown, choices: [])
        allow(instance).to receive(:fetch_task_custom_fields).and_return({ 'field1' => field })
        allow(instance).to receive(:construct_dependency).with(field).and_return(nil)

        result = instance.transform_task_custom_fields('field1' => 1)
        expect(result).to eq(field1: 1)
      end
    end

    context 'when field hash is empty' do
      it 'returns an empty hash' do
        allow(instance).to receive(:fetch_task_custom_fields).and_return({})

        result = instance.transform_task_custom_fields({})
        expect(result).to eq({})
      end
    end
  end

  describe '#fetch_task_custom_fields' do
    context 'when there are custom fields' do
      it 'returns a hash of custom fields' do
        custom_field = double('TicketField', name: 'custom field', custom: true)

        allow(Task::TaskFormHelper).to receive(:task_form_fields).and_return([custom_field])

        result = instance.fetch_task_custom_fields
        expect(result).to eq({ 'custom field' => custom_field })
      end
    end

    context 'when there are no custom fields' do
      it 'returns an empty hash' do
        allow(Task::TaskFormHelper).to receive(:task_form_fields).and_return([])

        result = instance.fetch_task_custom_fields
        expect(result).to eq({})
      end
    end

    context 'when there are mixed fields' do
      it 'returns a hash with only custom fields' do
        custom_field = double('TicketField', name: 'custom field 1', custom: true)
        standard_field = double('TicketField', name: 'standard field 1', custom: false)
        allow(Task::TaskFormHelper).to receive(:task_form_fields).and_return([custom_field, standard_field])

        result = instance.fetch_task_custom_fields
        expect(result).to eq({ 'custom field 1' => custom_field })
      end
    end

    context 'when Account.current is nil' do
      it 'raises an error' do
        allow(Account).to receive(:current).and_return(nil)

        expect { instance.fetch_task_custom_fields }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#transform_workspace_value' do
    context 'when workspace is found' do
      it 'returns the workspace api_name' do
        workspace = double('Workspace', id: 1, name: 'IT', api_name: 'it')
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache_by_display_ids).and_return({ 1 => workspace })

        expect(instance.transform_workspace_value(1)).to eq('it')
      end
    end

    context 'when workspace is not found' do
      it 'raises an error' do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache_by_display_ids).and_return({})

        expect { instance.transform_workspace_value(1) }.to raise_error('Dependency not found: Workspace')
      end
    end

    context 'when field_value is not an integer' do
      it 'raises an error' do
        expect { instance.transform_workspace_value('invalid') }.to raise_error('Dependency not found: Workspace')
      end
    end

    context 'when Account.current is nil' do
      it 'raises an error' do
        allow(Account).to receive(:current).and_return(nil)

        expect { instance.transform_workspace_value(1) }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#transform_value' do
    context 'when field_value is blank' do
      it 'returns the original field_value' do
        expect(instance.transform_value('field_name', nil)).to be_nil
        expect(instance.transform_value('field_name', '')).to eq('')
        expect(instance.transform_value('field_name', [])).to eq([])
      end
    end

    context 'when field_value is an array' do
      it 'transforms each value in the array' do
        allow(instance).to receive(:transform_value_to_api_name).with('choice 1', 'custom sample', :name).and_return('transformed_choice_1')
        allow(instance).to receive(:transform_value_to_api_name).with('choice 2', 'custom sample', :name).and_return('transformed_choice_2')
        expect(instance.transform_value('custom sample', ['choice 1', 'choice 2'])).to eq(%w[transformed_choice_1 transformed_choice_2])
      end
    end

    context 'when field_value is a single value' do
      it 'transforms the value correctly' do
        allow(instance).to receive(:transform_value_to_api_name).with('choice 1', 'custom sample field', :name).and_return('transformed_choice_1')
        expect(instance.transform_value('custom sample field', 'choice 1', :name)).to eq('transformed_choice_1')
      end
    end

    context 'when field_value is a complex object' do
      it 'logs the field_value and field_name' do
        expect(Rails.logger).to receive(:info).with("debug:: #{'choice 1'.inspect}, field_name:: custom sample field")
        allow(instance).to receive(:transform_value_to_api_name).with('choice 1', 'custom sample field', :name).and_return('transformed_choice_1')
        instance.transform_value('custom sample field', 'choice 1', :name)
      end
    end
  end

  describe '#transform_value_to_api_name' do
    context 'when field_value is in DEFAULT_VALUE' do
      it 'returns the original field_value' do
        expect(instance.transform_value_to_api_name('--', 'sample field', :name)).to eq('--')
        expect(helper_class::DEFAULT_VALUE).to eq(['--'])
      end
    end

    context 'when field_name is blank' do
      it 'returns the original field_value' do
        expect(instance.transform_value_to_api_name('value', '', :name)).to eq('value')
      end
    end

    context 'when field_name is :source' do
      it 'calls transform_source_value' do
        expect(instance).to receive(:transform_source_value).with('1').and_return('transformed_source')
        expect(instance.transform_value_to_api_name('1', 'source', :name)).to eq('transformed_source')
      end
    end

    context 'when field_name is :status' do
      it 'calls transform_status_value' do
        expect(instance).to receive(:transform_status_value).with('2').and_return('transformed_status')
        expect(instance.transform_value_to_api_name('2', 'status', :name)).to eq('transformed_status')
      end
    end

    context 'when field_name is in WF_LOOKUP_CLASS_MAPPER' do
      it 'calls transform_default_lookup_value' do
        expect(instance).to receive(:transform_default_lookup_value).with('send_email_to_agent', '1').and_return('prakash_freshworks_com')
        expect(instance.transform_value_to_api_name('1', 'send_email_to_agent', :name)).to eq('prakash_freshworks_com')
      end
    end

    context 'when field_name is a value in WF_LOOKUP_CLASS_MAPPER' do
      it 'calls lookup_value_by_class' do
        expect(instance).to receive(:lookup_value_by_class).with('Group', '2').and_return('Group India')
        expect(instance.transform_value_to_api_name('2', 'Group', :name)).to eq('Group India')
      end
    end

    context 'when field_name is in fields_list' do
      it 'calls transform_field_value' do
        field = double('TicketField', name: 'sample field 1', api_name: 'sample_field_1')
        allow(instance).to receive(:fields_list).and_return([field])
        expect(instance).to receive(:transform_field_value).with('sample choice 1', 'sample field 1', :name).and_return('sample_choice_1')
        expect(instance.transform_value_to_api_name('sample choice 1', 'sample field 1', :name)).to eq('sample_choice_1')
      end
    end

    context 'when field_name does not match any condition' do
      it 'returns the original field_value' do
        allow(instance).to receive(:fields_list).and_return([])
        allow(instance).to receive(:transform_default_lookup_value).with('unknown_field', 'choice to be returned')
        allow(instance).to receive(:lookup_value_by_class).with('unknown_field', 'choice to be returned')
        allow(instance).to receive(:transform_field_value).with('unknown_field', 'choice to be returned')
        allow(instance).to receive(:transform_source_value).with('choice to be returned')
        allow(instance).to receive(:transform_status_value).with('choice to be returned')

        expect(instance.transform_value_to_api_name('choice to be returned', 'unknown_field', :name)).to eq('choice to be returned')
        expect(instance).not_to have_received(:transform_default_lookup_value).with('unknown_field', 'choice to be returned')
        expect(instance).not_to have_received(:lookup_value_by_class).with('unknown_field', 'choice to be returned')
        expect(instance).not_to have_received(:transform_field_value).with('unknown_field', 'choice to be returned')
        expect(instance).not_to have_received(:transform_source_value).with('choice to be returned')
        expect(instance).not_to have_received(:transform_status_value).with('choice to be returned')
      end
    end
  end

  describe '#transform_field_value' do
    let(:field) { double('TicketField', name: 'multiselect dropdown field', api_name: 'multiselect_dropdown_field', field_type: 'custom_multi_select_dropdown') }

    context 'when field is found and field_type is in CUSTOM_FIELD_FOR_COL_NAME' do
      let(:field1) { double('TicketField', name: 'multiselect dropdown field', prefered_col_name: 'multiselect dropdown field', api_name: 'multiselect_dropdown_field', field_type: 'custom_multi_select_dropdown') }

      it 'transforms the field value using data source if present' do
        allow(instance).to receive(:fields_list).and_return([field1])
        allow(instance).to receive(:field_data_source).with(field1).and_return(:User)
        allow(instance).to receive(:transform_value_to_api_name).with('2', :User, :prefered_col_name).and_return('prakash_freshworks_com')

        result = instance.transform_field_value('2', 'multiselect dropdown field', :prefered_col_name)
        expect(result).to eq('prakash_freshworks_com')
      end

      it 'transforms the field value using picklist if data source is not present' do
        choice = double('PicklistChoice', id: 1, value: 'choice 1', api_name: 'choice_1')
        allow(instance).to receive(:fields_list).and_return([field1])
        allow(instance).to receive(:field_data_source).with(field1).and_return(nil)
        allow(instance).to receive(:fetch_picklist).with(field1, '1', :display_id).and_return(choice)
        allow(instance).to receive(:construct_dependency).with(choice, '1', instance.field_choice_module_type).and_return('choice_1')

        result = instance.transform_field_value('1', 'multiselect dropdown field', :prefered_col_name)
        expect(result).to eq('choice_1')
      end
    end

    context 'when field is found but field_type is not in CUSTOM_FIELD_FOR_COL_NAME' do
      it 'returns the original field value' do
        field = double('TicketField', name: 'sample text field', api_name: 'sample_text_field', field_type: :text)
        allow(instance).to receive(:fields_list).and_return([field])

        result = instance.transform_field_value('chennai', 'sample_text_field', :name)
        expect(result).to eq('chennai')
      end
    end

    context 'when field is not found' do
      it 'returns the original field value' do
        allow(instance).to receive(:fields_list).and_return([])

        result = instance.transform_field_value('choice 1', 'sample_text_field', :name)
        expect(result).to eq('choice 1')
      end
    end
  end

  describe '#fetch_picklist' do
    let(:field) { double('TicketField', name: 'dropdown field', api_name: 'dropdown_field', picklist_values: picklist_values) }

    context 'when picklist_values is empty' do
      let(:picklist_values) { [] }

      it 'returns nil' do
        result = instance.fetch_picklist(field, '1', :display_id)
        expect(result).to be_nil
      end
    end

    context 'when fetch_type is present in picklist values' do
      let(:picklist_values) { [{ display_id: '1', name: 'Option 1' }, { display_id: '2', name: 'Option 2' }] }

      it 'returns the correct picklist value' do
        result = instance.fetch_picklist(field, '1', :display_id)
        expect(result).to eq({ display_id: '1', name: 'Option 1' })
      end
    end

    context 'when fetch_type is not present in picklist values' do
      let(:picklist_values) { [{ display_id: '1', name: 'Option 1' }, { display_id: '2', name: 'Option 2' }] }

      it 'returns nil' do
        result = instance.fetch_picklist(field, '1', :non_existent_key)
        expect(result).to be_nil
      end
    end

    context 'when field_value is not present in picklist values' do
      let(:picklist_values) { [{ display_id: '1', name: 'Option 1' }, { display_id: '2', name: 'Option 2' }] }

      it 'returns nil' do
        result = instance.fetch_picklist(field, '3', :display_id)
        expect(result).to be_nil
      end
    end

    context 'when field_value is nil' do
      let(:picklist_values) { [{ display_id: '1', name: 'Option 1' }, { display_id: '2', name: 'Option 2' }] }

      it 'returns nil' do
        result = instance.fetch_picklist(field, nil, :display_id)
        expect(result).to be_nil
      end
    end
  end

  describe '#transform_default_lookup_value' do
    context 'when field_name is present in WF_LOOKUP_CLASS_MAPPER' do
      it 'calls lookup_value_by_class with the correct class name' do
        expect(instance).to receive(:lookup_value_by_class).with('User', '1').and_return('prakash_gmail_com')

        result = instance.transform_default_lookup_value('owner_id', '1')
        expect(result).to eq('prakash_gmail_com')
      end
    end

    context 'when field_name is not present in WF_LOOKUP_CLASS_MAPPER' do
      it 'returns same value' do
        result = instance.transform_default_lookup_value('text_field', 'sample')
        expect(result).to eq('sample')
      end
    end

    context 'when field_value is nil' do
      it 'returns nil' do
        result = instance.transform_default_lookup_value('sample_text_field', nil)
        expect(result).to be_nil
      end
    end

    context 'when field_name is blank' do
      it 'returns nil' do
        result = instance.transform_default_lookup_value('', 'field_value')
        expect(result).to eq('field_value')
      end
    end
  end

  describe '#lookup_value_by_class' do
    # let(:model_class) { double('User') }
    let(:model_instance) { double('User', id: 2, name: 'sample@freshservice.com', api_name: 'sample_freshservice_com') }

    before do
      # stub_const('ActiveRecord::Base', Class.new)
      # allow(ActiveRecord::Base).to receive(:const_get).with('User').and_return(model_class)
    end

    context 'when field_value is blank' do
      it 'returns the original field_value' do
        expect(instance.lookup_value_by_class('User', nil)).to be_nil
        expect(instance.lookup_value_by_class('Group', '')).to eq('')
      end
    end

    context 'when field_value is in GROUP_DEFAULT_VALUE' do
      it 'returns the original field_value' do
        expect(instance.lookup_value_by_class('User', '--')).to eq('--')
        expect(instance.lookup_value_by_class('User', '0')).to eq('0')
        expect(instance.lookup_value_by_class('User', 'agent_group')).to eq('agent_group')
      end
    end

    context 'when class_name is blank' do
      it 'returns the original field_value' do
        expect(instance.lookup_value_by_class('', 'field_value')).to eq('field_value')
      end
    end

    context 'when model is found' do
      it 'calls construct_dependency with the correct parameters' do
        allow(User).to receive(:find_by).with(id: '2').and_return(model_instance)
        expect(instance).to receive(:construct_dependency).with(model_instance, '2', :UserConfiguration).and_return('sample_freshservice_com')

        result = instance.lookup_value_by_class('User', '2')
        expect(result).to eq('sample_freshservice_com')
      end
    end

    context 'when model is not found' do
      it 'calls construct_dependency with nil model' do
        allow(User).to receive(:find_by).with(id: '3').and_return(nil)
        expect(instance).to receive(:construct_dependency).with(nil, '3', :UserConfiguration).and_return('3')

        result = instance.lookup_value_by_class('User', '3')
        expect(result).to eq('3')
      end
    end

    context 'when assoc_name is present' do
      before do
        allow(account).to receive(:safe_send).with('users').and_return(account.users)
      end

      it 'returns the api_name of the model' do
        user = account.users.first
        allow(instance).to receive(:construct_dependency).with(user, user.id, :UserConfiguration).and_return('api_name_of_user')

        result = instance.send(:lookup_value_by_class, :User, user.id)
        expect(result).to eq('api_name_of_user')
      end

      it 'handles nil model gracefully' do
        allow(instance).to receive(:construct_dependency).with(nil, -999, :UserConfiguration).and_return(-999)
        allow(account).to receive(:safe_send).with('users').and_return(account.users)
        result = instance.send(:lookup_value_by_class, :User, -999)
        expect(result).to(eq(-999))
      end
    end
  end
end
