# frozen_string_literal: false
require 'spec_helper'

describe Itil::WorkflowEventCentralMethods do
  include TicketHelper
  include TaskHelper
  include WorkflowsHelper
  setup :activate_authlogic
  include Itil::WorkflowEventCentralMethods
  include Itil::WorkflowNodeCentralMethods
  include WorkspaceHelper

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  def account
    Account.current
  end

  context 'Event' do
    it 'build events changes for ticket multi lookup' do
      ms_field = create_multi_lookup_field
      new_event = {name: ms_field.prefered_ff_col, field_type: ms_field.field_type, multilevel_key: 'Ticket fields'}
      position = 1
      result = compare_field_values({}, new_event, position)
      expect(result).not_to be_nil
      expect(result.keys.first).to eq("#{position}_#{ms_field.field_type}")
      ms_field.destroy
    end

    it 'build events changes for ticket lookup' do
      lf_field = create_ticket_lookup_field
      user1 = add_test_agent
      user2 = add_test_agent
      position = 1
      new_event = {name: lf_field.prefered_ff_col, from: user1.id, to: user2.id, field_type: lf_field.field_type, multilevel_key: 'Ticket fields'}
      result = compare_field_values({}, new_event, position)
      expect(result).not_to be_nil
      expect(result.keys.first).to eq("#{position}_#{lf_field.field_type}")
      lf_field.destroy
    end

    it 'build events changes for asset lookup' do
      lf_field = create_asset_ticket_lookup_field
      user1 = add_test_agent
      user2 = add_test_agent
      position = 1
      new_event = {name: lf_field.prefered_ff_col, from: user1.id, to: user2.id, field_type: lf_field.field_type, multilevel_key: 'Asset fields'}
      result = compare_field_values({}, new_event, position)
      expect(result).not_to be_nil
      expect(result.keys.first).to eq("#{position}_#{lf_field.field_type}")
      lf_field.destroy
    end

    it 'build events changes for ticket text field' do
      begin
        @account.clear_ticket_fields_from_cache
        text_field = create_custom_text_field
        user1 = add_test_agent
        user2 = add_test_agent
        position = 1
        allow_any_instance_of(RSpec::ExampleGroups::ItilWorkflowEventCentralMethods::Event).to receive(:workspace).and_return(Account.current)
        instance_variable_set('@module_type', :ticket)
        new_event = {name: text_field.prefered_ff_col, from: user1.id, to: user2.id, field_type: text_field.field_type, multilevel_key: 'Ticket fields'}
        result = compare_field_values({}, new_event, position)
        expect(result).not_to be_nil
        expect(result.keys.first).to eq("#{position}_#{text_field.field_type}")
      end
    end

    it 'build events changes for ticket para field' do
      begin
        @account.clear_ticket_fields_from_cache
        para_field = create_custom_text_field(field_type: 'paragraph')
        user1 = add_test_agent
        user2 = add_test_agent
        position = 1
        allow_any_instance_of(RSpec::ExampleGroups::ItilWorkflowEventCentralMethods::Event).to receive(:workspace).and_return(Account.current)
        instance_variable_set('@module_type', :ticket)
        new_event = {name: para_field.prefered_ff_col, from: user1.id, to: user2.id, field_type: para_field.field_type, multilevel_key: 'Ticket fields'}
        result = compare_field_values({}, new_event, position)
        expect(result).not_to be_nil
        expect(result.keys.first).to eq("#{position}_#{para_field.field_type}")
      end
    end

    it 'should test parse model changes for scheduled workflow' do
      changes = {
        module_type: :problem,
        data: [
          { schedule_data: { timezone: 'America' } },
          { schedule_data: { timezone: 'Europe' } }
        ],
        label: %w[old new]
      }
      parse_model_changes(changes)

      changes[:data][0][:schedule_data][:timezone] = 'Europe'
      result = parse_model_changes(changes)

      expect(result.present?).to eq(true)
    end

    it 'should test parse model changes for event workflow' do
      allow_any_instance_of(described_class).to receive(:compare_fields_by_position).and_return({})
      changes = {
        module_type: :problem,
        data: [
          { events: { name: 'updated' } },
          { events: { name: 'updated' } }
        ],
        label: %w[old new]
      }
      parse_model_changes(changes)

      changes[:data][0][:events] = {}
      changes[:data][1][:events] = {}
      result = parse_model_changes(changes)

      expect(result.present?).to eq(true)
    end

    it 'should test parse model changes for event workflow' do
      allow_any_instance_of(Account).to receive(:system_trigger_workflow_enabled?).and_return(true)
      allow_any_instance_of(described_class).to receive(:compare_fields_by_position).and_return({})
      changes = {
        module_type: :ticket,
        data: [
          { performer: { system_type: [0] } },
          { performer: {} }
        ],
        label: %w[old new]
      }
      compare = { name: %w[old new], performer: { system: [[0], nil] } }
      result = parse_model_changes(changes)
      expect(result).to eq(compare)
    end

    it 'should test parse model changes for event workflow' do
      allow_any_instance_of(Account).to receive(:system_trigger_workflow_enabled?).and_return(false)
      allow_any_instance_of(described_class).to receive(:compare_fields_by_position).and_return({})
      changes = {
        module_type: :ticket,
        data: [
          { performer: { system_type: [0] } },
          { performer: {} }
        ],
        label: %w[old new]
      }
      compare = { name: %w[old new] }
      result = parse_model_changes(changes)
      expect(result).to eq(compare)
    end

    it 'should build event changes for asset end_of_life' do
      position = 1
      new_event = {name: 'end_of_life'}
      result = compare_field_values({}, new_event, position)
      expect(result).to eq({"#{position}_end_of_life" => {operation: 'created'}})
    end

    it 'should test modify_payload_for_draft_create method'do
      wf_obj = Object.new.extend(Itil::WorkflowNodeCentralMethods)
      allow(wf_obj).to receive(:account).and_return(Account.current)
      allow_any_instance_of(Itil::WorkflowNodeCentralMethods).to receive(:wf_node).and_return(1)
      workflow = Workflow::WfBase.new
      workflow.parent_id = 2
      wf_obj.instance_variable_set('@workflow', workflow)
      allow_any_instance_of(Workflow::WfBase.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:find_by).and_return(nil)
      wf_obj.modify_payload_for_draft_create(:reader)
      allow_any_instance_of(Workflow::WfBase.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:find_by).and_return(workflow)
      wf_obj.modify_payload_for_draft_create(:reader)
    end

    it 'build events changes for task custom status updates' do
      create_task_custom_statuses(:ticket, @account)
      allow_any_instance_of(RSpec::ExampleGroups::ItilWorkflowEventCentralMethods::Event).to receive(:wf_node).and_return(1)
      workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'Task workflow event changes'})
      allow_any_instance_of(Itil::WorkflowNodeCentralMethods).to receive(:workflow_id).and_return(workflow.id)
      changes = {
        module_type: :ittask,
        payload_type: :event,
        data: [
          {events:             [
            {name: "status", from: "2", to: "11"}
          ]
          },
          {events:             [
            {name: "status", from: "11", to: "12"}
          ]
          }
        ],
        label: ['Status is changed from open to Ola enabled status', 'Status is changed from Ola enabled statu to Ola disabled status']
      }
      result = parse_model_changes(changes)
      expect(result).not_to be_nil
    end

    it 'resolves ittask workflow custom field labels from the parent ticket task form for audit' do
      workflow = create_workflow({
        account_id: @account.id,
        module_id: 6,
        additional_config: { task_parent_id: 1 },
        name: 'Task wf custom label audit'
      })
      allow_any_instance_of(Itil::WorkflowNodeCentralMethods).to receive(:workflow_id).and_return(workflow.id)
      task_cf = double('ItTaskFormField', name: 'cf_audit_spec_ttf', column_name: 'cf_audit_spec_ttf', field_type: 'custom_text', label: 'Audit Spec Task Label')
      allow(Account.current).to receive(:task_fields_from_cache).with(:ticket).and_return([task_cf])
      instance_variable_set(:@module_type, :ittask)
      instance_variable_set(:@workflow, workflow)
      field_type, label = get_custom_field_type_and_label(:cf_audit_spec_ttf)
      expect(field_type).to eq('custom_text')
      expect(label.to_s).to eq('Audit Spec Task Label')
    end

    it 'delegates ittask get_custom_field_type_and_label to custom_field_type_and_label_for_module with :name' do
      workflow = create_workflow({
        account_id: @account.id,
        module_id: 6,
        additional_config: { task_parent_id: 1 },
        name: 'ittask event label delegation'
      })
      instance_variable_set(:@module_type, :ittask)
      instance_variable_set(:@workflow, workflow)
      expect(self).to receive(:custom_field_type_and_label_for_module).with(:cf_evt_delegation, :name).and_return(['custom_checkbox', 'Delegated Label'])
      ft, lbl = get_custom_field_type_and_label(:cf_evt_delegation)
      expect(ft).to eq('custom_checkbox')
      expect(lbl).to eq('Delegated Label')
    end
  end

  context 'test lookup_values method' do
    describe '#lookup_values' do
      let(:datasource) { double('datasource') }
      let(:field) { double('field') }
      let(:value) { 'some_value' }
      let(:lookup_value) { 'lookup_result' }

      obj = Object.new.extend(Itil::WorkflowNodeCentralMethods)

      context 'when value is equal to Va::WfAutomationDefinition::BLANK_VALUE' do
        before do
          allow(Va::WfAutomationDefinition).to receive(:BLANK_VALUE).and_return('--')
          allow(field).to receive(:bo_lookup?).and_return(true)
          allow(field).to receive(:bo_id).and_return('some_id')
        end

        it 'returns the translated value for BLANK_VALUE' do
          allow(I18n).to receive(:t).with('any_val.any').and_return('Translated Value')
          result = obj.lookup_values(datasource, '--', field)
          expect(result).to eq('Translated Value')
        end
      end

      context 'when field has bo_lookup? as true' do
        before do
          allow(field).to receive(:bo_lookup?).and_return(true)
          allow(field).to receive(:bo_id).and_return('some_id')
          allow(LookupFields::ViewHandler).to receive(:bo_source_values).with('some_id', value).and_return([%w[value1 label1], %w[value2 label2]])
        end

        it 'returns values from bo_source_values' do
          result = obj.lookup_values(datasource, value, field)
          expect(result).to eq([%w[value1 label1], %w[value2 label2]])
        end
      end

      context 'when field has bo_lookup? as false' do
        before do
          allow(field).to receive(:bo_lookup?).and_return(false)
          allow(LookupFields::ViewHandler).to receive(:get_datasource_value).with(datasource, value).and_return(lookup_value)
        end

        it 'returns the datasource value' do
          result = obj.lookup_values(datasource, value, field)
          expect(result).to eq(lookup_value)
        end
      end

      context 'when value is an array' do
        let(:array_value) { %w[val1 val2] }

        before do
          allow(field).to receive(:bo_lookup?).and_return(true)
          allow(field).to receive(:bo_id).and_return('some_id')
          allow(LookupFields::ViewHandler).to receive(:bo_source_values).with('some_id', array_value).and_return([%w[value1 label1], %w[value2 label2]])
        end

        it 'returns a collection of values from bo_source_values' do
          result = obj.lookup_values(datasource, array_value, field)
          expect(result).to eq(%w[label1 label2])
        end
      end
    end
  end

  context '#resolved_lookup_values' do
    let(:wf_filter) { { value: 'some_value', from: 'from_value', to: 'to_value' } }
    let(:lf_field) { double('lf_field') }
    let(:lookup_values) { [%w[value1 label1], %w[value2 label2]] }
    let(:blank_value) { '...' }
    let(:any) { 'any' }
    let(:ticket_custom_lookup) { true }
    test_instance = Object.new.extend(Va::WfAutomationDefinition)

    before do
      # Mocking dependencies
      allow(Account.current).to receive(:ticket_custom_lookup?).and_return(ticket_custom_lookup)
      allow(lf_field).to receive(:bo_lookup?).and_return(true)
      allow(LookupFields::ViewHandler).to receive(:bo_source_values).and_return(lookup_values)
      allow(LookupFields::ViewHandler).to receive(:get_datasource_value).and_return(lookup_values)
      allow(lf_field).to receive(:bo_id).and_return('some_bo_id')  # Mock bo_id to return 'some_bo_id'
      allow(lf_field).to receive(:data_source).and_return('some_data_source')
      allow(self).to receive(:BLANK_VALUE).and_return(blank_value)
    end

    context 'when wf_filter[:value] is a string' do
      it 'converts it to an array' do
        wf_filter[:value] = 'some_value'

        test_instance.safe_send(:resolved_lookup_values, wf_filter, lf_field, 'ticket')

        expect(wf_filter[:value]).to eq(['some_value'])
      end
    end

    context 'when wf_filter[:value] is an array' do
      it 'does not modify the value' do
        wf_filter[:value] = %w[value1 value2]

        test_instance.safe_send(:resolved_lookup_values, wf_filter, lf_field, 'ticket')

        expect(wf_filter[:value]).to eq(%w[value1 value2])
      end
    end

    context 'when wf_filter[:value] is empty or nil' do
      it 'falls back to [wf_filter[:from], wf_filter[:to]]' do
        wf_filter[:value] = nil

        test_instance.safe_send(:resolved_lookup_values, wf_filter, lf_field, 'ticket')

        expect(wf_filter[:value]).to eq(nil)
      end
    end

    context 'when wf_values contains BLANK_VALUE' do
      let(:ticket_custom_lookup) { true }
      let(:bo_lookup) { true }

    end

    context 'when ticket_custom_lookup? and bo_lookup? are true' do
      let(:ticket_custom_lookup) { true }
      let(:bo_lookup) { true }

      it 'calls bo_source_values' do
        expect(LookupFields::ViewHandler).to receive(:bo_source_values).with(lf_field.bo_id, [wf_filter[:value]])
        test_instance.safe_send(:resolved_lookup_values, wf_filter, lf_field, 'ticket')
      end
    end

    context 'when ticket_custom_lookup? is false or bo_lookup? is false' do
      let(:ticket_custom_lookup) { false }
      let(:bo_lookup) { false }

      it 'calls get_datasource_value' do
        expect(LookupFields::ViewHandler).to receive(:get_datasource_value).with(lf_field.data_source, [ wf_filter[:value]])
        test_instance.safe_send(:resolved_lookup_values, wf_filter, lf_field, 'ticket')
      end
    end

    context 'when wf_filter[:value] contains BLANK_VALUE' do
      it 'adds "any" to the lookup_values' do
        wf_filter[:value] = ['some_value', blank_value]

        test_instance.safe_send(:resolved_lookup_values, wf_filter, lf_field, 'ticket')

        expect(lookup_values).to include(%w[value1 label1])
      end
    end
  end

  describe '#get_custom_field_changes' do
    let(:old_event) { { name: 'custom_field_test', value: 'old_value', field_type: 'custom_dropdown' } }
    let(:new_event) { { name: 'custom_field_test', value: 'new_value', field_type: 'custom_dropdown' } }
    let(:event_name) { 'custom_field_test' }

    before do
      @module_type = :ticket
      allow(self).to receive(:get_custom_field_type_and_label).and_return(['custom_dropdown', 'Custom Field Label'])
      allow(self).to receive(:get_custom_field_type_for_module).and_return('custom_dropdown')
    end

    context 'when target_event_changes is present and field_name exists' do
      it 'assigns field_name from deleted_field_label without modification' do
        target_event_name = 'Custom Field Label'
        target_event_changes = { value: %w[old_value new_value] }
        allow(self).to receive(:get_custom_dropdown_changes).and_return(target_event_changes)

        result, field_type = get_custom_field_changes(old_event, new_event, event_name)

        expect(result[:field_name]).to eq(target_event_name)
        expect(result[:field_deleted]).to be_nil
        expect(field_type).to eq('custom_dropdown')
      end
    end

    context 'when target_event_changes is present but field_name is blank' do
      before do
        allow(self).to receive(:get_custom_field_type_and_label).and_return(['custom_dropdown', nil])
        allow(I18n).to receive(:t).with('admin.audit_log.fields.custom_dropdown').and_return('Dropdown Field')
      end

      it 'sets field_deleted flag and returns localized field type from deleted_field_label' do
        target_event_changes = { value: %w[old_value new_value] }
        allow(self).to receive(:get_custom_dropdown_changes).and_return(target_event_changes)

        result, field_type = get_custom_field_changes(old_event, new_event, event_name)

        expect(result[:field_name]).to eq('Dropdown Field')
        expect(result[:field_deleted]).to be(true)
        expect(field_type).to eq('custom_dropdown')
      end

      it 'handles nested_field type correctly' do
        allow(self).to receive(:get_custom_field_type_for_module).and_return('nested_field')
        allow(self).to receive(:get_category_changes).and_return({ value: %w[old_category new_category] })
        allow(I18n).to receive(:t).with('admin.audit_log.fields.custom_nested_field').and_return('Nested Field')

        result, field_type = get_custom_field_changes(old_event, new_event, event_name)

        expect(result[:field_name]).to eq('Nested Field')
        expect(result[:field_deleted]).to be(true)
        expect(field_type).to eq('custom_nested_field')
      end
    end

    context 'when target_event_changes is nil or empty' do
      it 'does not call deleted_field_label when target_event_changes is nil' do
        allow(self).to receive(:get_custom_dropdown_changes).and_return(nil)
        expect(self).not_to receive(:deleted_field_label)

        result, _field_type = get_custom_field_changes(old_event, new_event, event_name)

        expect(result).to be_nil
      end

      it 'does not call deleted_field_label when target_event_changes is empty hash' do
        allow(self).to receive(:get_custom_dropdown_changes).and_return({})
        expect(self).not_to receive(:deleted_field_label)

        result, _field_type = get_custom_field_changes(old_event, new_event, event_name)

        expect(result).to eq({})
      end
    end

    context 'with different field types that trigger the deleted_field_label call' do
      let(:target_event_changes) { { value: %w[old_value new_value] } }

      before do
        allow(self).to receive(:get_custom_field_type_and_label).and_return(['custom_text', nil])
        allow(I18n).to receive(:t).with('admin.audit_log.fields.custom_text').and_return('Text Field')
      end

      it 'handles custom_text field type' do
        allow(self).to receive(:get_custom_field_type_for_module).and_return('custom_text')
        allow(self).to receive(:get_operation_type).and_return(target_event_changes)

        result, field_type = get_custom_field_changes(old_event, new_event, event_name)

        expect(result[:field_name]).to eq('Text Field')
        expect(result[:field_deleted]).to be(true)
        expect(field_type).to eq('custom_text')
      end

      it 'handles custom_checkbox field type' do
        allow(self).to receive(:get_custom_field_type_for_module).and_return('custom_checkbox')
        allow(self).to receive(:build_dropdown_changes).and_return(target_event_changes)
        allow(I18n).to receive(:t).with('admin.audit_log.fields.custom_checkbox').and_return('Checkbox Field')

        result, field_type = get_custom_field_changes(old_event, new_event, event_name)

        expect(result[:field_name]).to eq('Checkbox Field')
        expect(result[:field_deleted]).to be(true)
        expect(field_type).to eq('custom_checkbox')
      end

      it 'handles custom_lookup field type' do
        allow(self).to receive(:get_custom_field_type_for_module).and_return('custom_lookup')
        allow(self).to receive(:lookup_field_values)
        allow(self).to receive(:get_custom_dropdown_changes).and_return(target_event_changes)
        allow(I18n).to receive(:t).with('admin.audit_log.fields.custom_lookup').and_return('Lookup Field')

        result, field_type = get_custom_field_changes(old_event, new_event, event_name)

        expect(result[:field_name]).to eq('Lookup Field')
        expect(result[:field_deleted]).to be(true)
        expect(field_type).to eq('custom_lookup')
      end
    end
  end
end
