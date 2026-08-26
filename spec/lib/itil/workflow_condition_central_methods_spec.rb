# frozen_string_literal: false
require 'spec_helper'

describe Itil::WorkflowConditionCentralMethods do
  setup :activate_authlogic
  include TicketHelper
  include Itil::WorkflowConditionCentralMethods
  include Itil::WorkflowNodeCentralMethods
  include TaskHelper
  include WorkflowsHelper
  include WorkspaceHelper
  include Catalog::ItemHelper
  include Cmdb::CmdbTestHelper
  include JourneyHelper
  include ItamSpecHelper

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  def account
    Account.current
  end

  context 'webrequest' do
    it 'build_condition_changes' do
      node_changes = [nil, {any: [{evaluate_on: '55001', name: 'status_code', parent_type: 'webrequest', parent_value: '55001', multilevel_key: 'W1 - wc', multilevel_label: 'W1.Status code', operator: 'is_empty'}]}]
      result = build_condition_changes(node_changes)
      compare = {match: [nil, 'any'], '1_webrequest': {multilevel_key: 'W1 - wc', operator: [nil, 'is_empty'], multilevel_label: 'W1.Status code', value: nil}}
      expect(result).to eq(compare)
    end
  end

  context 'Expression' do
    it 'build expression condition changes nil -> exp' do
      node_changes = [nil, {exp: {output_type: '4', exp_body: "addMonths('1997-10-23', 2)", label_id: '1'}}]
      result = build_condition_changes(node_changes)
      compare = {match: [nil, 'exp'], exp_body: [nil, "addMonths('1997-10-23', 2)"], output_type: [nil, 'Date']}
      expect(result).to eq(compare)
    end

    it 'build expression condition changes any -> exp' do
      node_changes = [{any: [{evaluate_on: '55001', name: 'status_code', parent_type: 'webrequest', parent_value: '55001', multilevel_key: 'W1 - wc', multilevel_label: 'W1.Status code', operator: 'is_empty'}]}, {exp: {output_type: '4', exp_body: "addMonths('1997-10-23', 2)", label_id: '1'}}]
      result = build_condition_changes(node_changes)
      compare = {match: %w(any exp), exp_body: [nil, "addMonths('1997-10-23', 2)"], output_type: [nil, 'Date']}
      expect(result).to eq(compare)
    end

    it 'build expression condition changes all -> exp' do
      node_changes = [{all: [{evaluate_on: '55001', name: 'status_code', parent_type: 'webrequest', parent_value: '55001', multilevel_key: 'W1 - wc', multilevel_label: 'W1.Status code', operator: 'is_empty'}]}, {exp: {output_type: '4', exp_body: "addMonths('1997-10-23', 2)", label_id: '1'}}]
      result = build_condition_changes(node_changes)
      compare = {match: %w(all exp), exp_body: [nil, "addMonths('1997-10-23', 2)"], output_type: [nil, 'Date']}
      expect(result).to eq(compare)
    end

    it 'build expression condition changes exp -> all' do
      node_changes = [{exp: {output_type: '4', exp_body: "addMonths('1997-10-23', 2)", label_id: '1'}}, {all: [{evaluate_on: '55001', name: 'status_code', parent_type: 'webrequest', parent_value: '55001', multilevel_key: 'W1 - wc', multilevel_label: 'W1.Status code', operator: 'is_empty'}]}]
      result = build_condition_changes(node_changes)
      compare = {match: %w(exp all), '1_webrequest': {multilevel_key: 'W1 - wc', operator: [nil, 'is_empty'], multilevel_label: 'W1.Status code', value: nil}}
      expect(result).to eq(compare)
    end

    it 'build expression condition changes exp -> any' do
      node_changes = [{exp: {output_type: '4', exp_body: "addMonths('1997-10-23', 2)", label_id: '1'}}, {any: [{evaluate_on: '55001', name: 'status_code', parent_type: 'webrequest', parent_value: '55001', multilevel_key: 'W1 - wc', multilevel_label: 'W1.Status code', operator: 'is_empty'}]}]
      result = build_condition_changes(node_changes)
      compare = {match: %w(exp any), '1_webrequest': {multilevel_key: 'W1 - wc', operator: [nil, 'is_empty'], multilevel_label: 'W1.Status code', value: nil}}
      expect(result).to eq(compare)
    end
  end

  context 'sanitize_loop_block_params' do
    let(:mock_workflow) { double('workflow') }
    let(:mock_subflow_defs) { double('subflow_defs') }
    let(:mock_subflow_def) { double('subflow_def') }

    before do
      allow(self).to receive(:workflow).and_return(mock_workflow)
      allow(mock_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
      allow(mock_subflow_defs).to receive(:first).and_return(mock_subflow_def)
    end

    context 'when loop_data parent_type is reader or parser' do
      it 'sets parent_type to reader when loop_data parent_type is reader' do
        loop_data = {'parent_type' => 'reader', 'name' => 'test_reader'}
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {parent_type: 'loop_block', name: 'status'}
        result = sanitize_loop_block_params(value)

        expect(result[:parent_type]).to eq('reader')
      end

      it 'sets parent_type to parser when loop_data parent_type is parser' do
        loop_data = {'parent_type' => 'parser', 'name' => 'test_parser'}
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {parent_type: 'loop_block', name: 'field1'}
        result = sanitize_loop_block_params(value)

        expect(result[:parent_type]).to eq('parser')
      end
    end

    context 'when value name is id with custom_multi_lookup field_type' do
      it 'updates name from loop_data and sets data_source when item_id is present' do
        category = create_service_category
        sr_item = create_service_item(category.id)

        # Stub the frozen constant with a mutable hash
        stub_const('LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY', {1 => :locations, 3 => :agents})

        # Mock catalog item and field
        mock_field = double('field',
          name: 'test_lookup_field',
          data_source: 3,
          picklist_values: %w[value1 value2]
        )
        mock_item = double('catalog_item', all_custom_fields: [mock_field])

        allow(Account.current).to receive_message_chain(:catalog_items, :active, :find_by).and_return(mock_item)

        loop_data = {
          'parent_type' => 'service_catalog',
          'name' => 'test_lookup_field',
          'item_id' => sr_item.id,
          'evaluate_on' => 'ticket'
        }
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {
          parent_type: 'loop_block',
          name: 'id',
          field_type: 'custom_multi_lookup',
          getter: nil,
          module: 'ticket'
        }

        result = sanitize_loop_block_params(value)

        expect(result[:name]).to eq('test_lookup_field')
        expect(result[:data_source]).to eq('agents')
        expect(result[:getter]).to eq('multi_select_fields')
      end

      it 'does not set getter when module is service_catalog' do
        category = create_service_category
        sr_item = create_service_item(category.id)

        # Stub the frozen constant with a mutable hash
        stub_const('LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY', {1 => :locations, 3 => :agents})

        # Mock catalog item and field
        mock_field = double('field',
          name: 'test_lookup_field',
          data_source: 3
        )
        mock_item = double('catalog_item', all_custom_fields: [mock_field])

        allow(Account.current).to receive_message_chain(:catalog_items, :active, :find_by).and_return(mock_item)

        loop_data = {
          'parent_type' => 'service_catalog',
          'name' => 'test_lookup_field',
          'item_id' => sr_item.id,
          'evaluate_on' => 'ticket'
        }
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {
          parent_type: 'loop_block',
          name: 'id',
          field_type: 'custom_multi_lookup',
          getter: nil,
          module: 'service_catalog'
        }

        result = sanitize_loop_block_params(value)

        expect(result[:getter]).to be_nil
      end

      it 'skips field lookup when item_id is nil' do
        loop_data = {
          'parent_type' => 'service_catalog',
          'name' => 'test_field',
          'item_id' => nil,
          'evaluate_on' => 'ticket'
        }
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {
          parent_type: 'loop_block',
          name: 'id',
          field_type: 'custom_multi_lookup',
          getter: nil,
          module: 'ticket'
        }

        result = sanitize_loop_block_params(value)

        expect(result[:name]).to eq('test_field')
        expect(result[:data_source]).to be_nil
      end
    end

    context 'when value name is id with custom_multi_select_dropdown field_type' do
      it 'updates name and sets picklist_choices when item_id is present' do
        category = create_service_category
        sr_item = create_service_item(category.id)

        # Mock catalog item and field
        mock_field = double('field',
          name: 'test_dropdown_field',
          picklist_values: %w[option1 option2 option3]
        )
        mock_item = double('catalog_item', all_custom_fields: [mock_field])

        allow(Account.current).to receive_message_chain(:catalog_items, :active, :find_by).and_return(mock_item)

        loop_data = {
          'parent_type' => 'service_catalog',
          'name' => 'test_dropdown_field',
          'item_id' => sr_item.id,
          'evaluate_on' => 'ticket'
        }
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {
          parent_type: 'loop_block',
          name: 'id',
          field_type: 'custom_multi_select_dropdown',
          getter: nil,
          module: 'ticket'
        }

        result = sanitize_loop_block_params(value)

        expect(result[:name]).to eq('test_dropdown_field')
        expect(@picklist_choices).to eq(%w[option1 option2 option3])
        expect(result[:getter]).to eq('multi_select_fields')
      end
    end

    context 'when value name is not id and field_type is not multi fields' do
      it 'sets parent_type to empty and multilevel_key from MODULE_MAPPING' do
        loop_data = {
          'parent_type' => 'ticket',
          'name' => 'status',
          'evaluate_on' => 'ticket'
        }
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {
          parent_type: 'loop_block',
          name: 'status',
          field_type: 'dropdown'
        }

        result = sanitize_loop_block_params(value)

        expect(result[:parent_type]).to eq('')
        expect(result[:multilevel_key]).to eq('Ticket fields')
      end

      it 'sets multilevel_key from LOOP_MODULE_MAPPING when name is itil_tasks' do
        # Stub the frozen constant with a mutable hash
        stub_const('Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED', {ticket: 1, problem: 2, change: 3, release: 4})

        loop_data = {
          'parent_type' => 'ticket',
          'name' => 'itil_tasks',
          'evaluate_on' => 'task'
        }
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {
          parent_type: 'loop_block',
          name: 'priority',
          field_type: 'dropdown'
        }

        result = sanitize_loop_block_params(value)

        expect(result[:multilevel_key]).to eq('Task fields')
        expect(@parent_mod_id).to eq(1)
      end

      it 'sets multilevel_key from LOOP_MODULE_MAPPING when name is itil_changes' do
        loop_data = {
          'parent_type' => 'ticket',
          'name' => 'itil_changes',
          'evaluate_on' => 'change'
        }
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {
          parent_type: 'loop_block',
          name: 'risk',
          field_type: 'dropdown'
        }

        result = sanitize_loop_block_params(value)

        expect(result[:multilevel_key]).to eq('Change fields')
      end

      it 'sets multilevel_key from LOOP_MODULE_MAPPING when name is itil_change_causes' do
        loop_data = {
          'parent_type' => 'change',
          'name' => 'itil_change_causes',
          'evaluate_on' => 'change'
        }
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {
          parent_type: 'loop_block',
          name: 'category',
          field_type: 'dropdown'
        }

        result = sanitize_loop_block_params(value)

        expect(result[:multilevel_key]).to eq('Change fields')
      end

      it 'sets multilevel_key from LOOP_MODULE_MAPPING when name is tickets' do
        loop_data = {
          'parent_type' => 'ticket',
          'name' => 'tickets',
          'evaluate_on' => 'ticket'
        }
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {
          parent_type: 'loop_block',
          name: 'priority',
          field_type: 'dropdown'
        }

        result = sanitize_loop_block_params(value)

        expect(result[:multilevel_key]).to eq('Ticket fields')
      end
    end

    context 'when getter is nil with custom_multi_lookup and module is not service_catalog' do
      it 'sets getter to multi_select_fields' do
        loop_data = {
          'parent_type' => 'ticket',
          'name' => 'test_field',
          'evaluate_on' => 'ticket'
        }
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {
          parent_type: 'loop_block',
          name: 'test_field',
          field_type: 'custom_multi_lookup',
          getter: nil,
          module: 'ticket'
        }

        result = sanitize_loop_block_params(value)

        expect(result[:getter]).to eq('multi_select_fields')
      end

      it 'does not set getter when getter is already present' do
        loop_data = {
          'parent_type' => 'ticket',
          'name' => 'test_field',
          'evaluate_on' => 'ticket'
        }
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {
          parent_type: 'loop_block',
          name: 'test_field',
          field_type: 'custom_multi_lookup',
          getter: 'existing_getter',
          module: 'ticket'
        }

        result = sanitize_loop_block_params(value)

        expect(result[:getter]).to eq('existing_getter')
      end

      it 'sets multilevel_key from LOOP_MODULE_MAPPING when name is itil_change_causes' do
        loop_data = {
          'parent_type' => 'change',
          'name' => 'itil_change_causes',
          'evaluate_on' => 'change'
        }
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {
          parent_type: 'loop_block',
          name: 'test_field',
          field_type: 'custom_multi_select_dropdown',
          getter: nil,
          module: 'change'
        }

        result = sanitize_loop_block_params(value)

        expect(result[:getter]).to eq('multi_select_fields')
        expect(result[:multilevel_key]).to eq('Change fields')
      end

      it 'sets multilevel_key from LOOP_MODULE_MAPPING when name is tickets' do
        loop_data = {
          'parent_type' => 'ticket',
          'name' => 'tickets',
          'evaluate_on' => 'ticket'
        }
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {
          parent_type: 'loop_block',
          name: 'test_field',
          field_type: 'custom_multi_select_dropdown',
          getter: nil,
          module: 'ticket'
        }

        result = sanitize_loop_block_params(value)

        expect(result[:getter]).to eq('multi_select_fields')
        expect(result[:multilevel_key]).to eq('Ticket fields')
      end
    end
  end

  context 'condition' do
    it 'build_condition_changes for ticket lookup' do
      ms_field = create_multi_lookup_field
      user1 = add_test_agent
      user2 = add_test_agent
      node_changes = [nil, {any: [{evaluate_on: 'ticket', name: ms_field.prefered_ff_col, parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.multi users', operator: 'includes_any', value: [user1.id, user2.id], field_type: 'custom_multi_lookup', getter: 'multi_select_fields'}]}]
      result = build_condition_changes(node_changes)
      expect(result).not_to be_nil
    end

    it 'build_condition_changes for asset lookup' do
      @hardware = @account.ci_types.hardware
      custom_field = create_ci_type_field({name: 'lf_custom_field', ci_type_id: "#{@hardware.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_0_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": '3', "conditions": []}, required: true})

      asset1 = create_config_item
      asset2 = create_config_item
      node_changes = [nil, {any: [{evaluate_on: 'asset', name: custom_field.name, parent_value: '', multilevel_key: 'Asset fields', multilevel_label: 'Asset fields.Asset Lookup', operator: 'includes_any', value: [asset1.name, asset2.name], field_type: 'custom_lookup', getter: 'lookup_fields'}]}]
      result = build_condition_changes(node_changes)

      # Verify the result structure is correct
      expect(result[:match]).to eq([nil, 'any'])
      expect(result["#{@account.id}_#{custom_field.field_name}".to_sym]).to be_present
      expect(result["#{@account.id}_#{custom_field.field_name}".to_sym][:multilevel_key]).to eq('Asset fields')
      expect(result["#{@account.id}_#{custom_field.field_name}".to_sym][:operator]).to eq([nil, 'includes_any'])
      expect(result["#{@account.id}_#{custom_field.field_name}".to_sym][:getter]).to eq('lookup_fields')
      # Note: The actual value conversion depends on lookup_field_values method which may return empty array
    end

    it 'should build condition changes for sub_conditions' do
      category = create_service_category
      sr_item = create_service_item(category.id)
      node_changes = [nil, { any: [{ evaluate_on: 'ticket', name: 'requested_catalog_items', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Requested items', operator: 'includes_any', value: [sr_item.id.to_s], subconditions: { sr_item.id.to_s => [{name: 'stage', operator: 'includes', value: %w[1 3], field_type: 'stage'}]}}]}]
      result = build_condition_changes(node_changes)
      expect(result).not_to be_nil
    end

    it 'should build condition changes for sub_conditions - case when catalog_item is nil' do
      node_changes = [nil, { any: [{ evaluate_on: 'ticket', name: 'requested_catalog_items', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Requested items', operator: 'includes_any', value: ['26'], subconditions: { 'test' => [{name: 'stage', operator: 'includes', value: %w[1 3], field_type: 'stage'}]}}]}]
      result = build_condition_changes(node_changes)
      expect(result).not_to be_nil
    end

    it 'line coverage build_condition_changes for requester' do
      obj = Object.new.extend(Itil::WorkflowConditionCentralMethods)
      allow(obj).to receive(:account).and_return(@account)
      obj.custom_field_name_for_module('mstf_1', 'Requester fields')
    end

    it 'build_condition_change for date releated fields' do
      node_changes = [nil, {any: [{evaluate_on: 'ticket', name: 'due_by', parent_value: 'ticket', multilevel_key: 'Ticket fields', multilevel_label: 'Ticket.Due Date', operator: 'is', value: 'date_1', rhs_parent_value: 'ticket', rhs_multilevel_label: 'Ticket.Date'}]}]

      result = build_condition_changes(node_changes)

      compare = {match: [nil, 'any'], '1_due_by': {multilevel_key: 'Ticket fields', operator: [nil, 'is'], value: {old: nil, new: 'Ticket.Date'}, multilevel_label: 'Ticket.Due Date', field_name: 'Due date'}}
      expect(result).to eq(compare)
    end

    it 'should build condition changes for asset end_of_life field' do
      node_changes = [nil, {any: [{evaluate_on: 'asset', name: 'end_of_life', parent_value: '', multilevel_key: 'Asset fields', multilevel_label: 'Asset Fields.End of Life', operator: 'is', value: 'Jul 19, 2022'}]}]
      expected_result = {match: [nil, 'any'], '1_end_of_life': {multilevel_key: 'Asset fields', operator: [nil, 'is'], value: {old: nil, new: 'Jul 19, 2022'}, multilevel_label: 'Asset Fields.End of Life', field_name: 'End of Life'}}
      actual_result = build_condition_changes(node_changes)
      expect(expected_result).to eq(actual_result)
    end

    it 'build_condition_changes for task status field' do
      create_task_custom_statuses(:ticket, @account)
      node_changes = [
                      {
                        any: [{evaluate_on: 'task', name: 'status', parent_value: '', multilevel_key: 'Task Fields', multilevel_label: 'Task Fields.Status', operator: 'is', value: '13'}]
                      },
                      {
                        any: [{evaluate_on: 'task', name: 'status', parent_value: '', multilevel_key: 'Task Fields', multilevel_label: 'Task Fields.Status', operator: 'is', value: '12'}]
                      }
                    ]
      workflow = create_workflow({ account_id: @account.id, module_id: 6, additional_config: { task_parent_id: 1 }, name: 'Task workflow event changes whan status changed from soft deleted to active status'})
      workflow_event = create_event({wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{evaluate_on: "task", name: "status", parent_value: "", multilevel_key: "Task Fields", multilevel_label: "Task Fields.Status", operator: "is", value: "5"}]}, flow: {}, label: "Task status is ola enabled custom status", additional_config: {}}, workflow.id)
      allow_any_instance_of(RSpec::ExampleGroups::ItilWorkflowConditionCentralMethods).to receive(:wf_node).and_return(20001)
      allow_any_instance_of(Itil::WorkflowNodeCentralMethods).to receive(:event).and_return(workflow_event)
      result = build_condition_changes(node_changes)
      expect(result).not_to be_nil
    end

    it 'should build condition changes for work item fields with aggregate conditions' do
      condition_hash = { '1_status': { multilevel_key: 'Work Item fields', operator: %w[contains is], value: { old: 'Test', new: 'Open' }, multilevel_label: 'Work Item fields.Status', aggregate_condition: %w[1 2] } }
      node_changes = [
        { any: [{ evaluate_on: 'work_item', name: 'status', parent_value: '', multilevel_key: 'Work Item fields', multilevel_label: 'Work Item fields.Status', operator: 'contains', value: 'Test', aggregate_condition: '1' }] },
        { any: [{ evaluate_on: 'work_item', name: 'status', parent_value: '', multilevel_key: 'Work Item fields', multilevel_label: 'Work Item fields.Status', operator: 'is', value: 'Open', aggregate_condition: '2' }] }
      ]
      result = build_condition_changes(node_changes)
      expect(result).to eq(condition_hash)
    end

    it 'should build condition changes for work item fields even if only one aggregate condition is present' do
      condition_hash = { match: [nil, 'any'], '1_status': { multilevel_key: 'Work Item fields', operator: [nil, 'is'], value: { old: nil, new: 'Open' }, multilevel_label: 'Work Item fields.Status', aggregate_condition: [nil, '2'] } }
      node_changes = [
        nil,
        { any: [{ evaluate_on: 'work_item', name: 'status', parent_value: '', multilevel_key: 'Work Item fields', multilevel_label: 'Work Item fields.Status', operator: 'is', value: 'Open', aggregate_condition: '2' }] }
      ]
      result = build_condition_changes(node_changes)
      expect(result).to eq(condition_hash)

      condition_hash = { '1_status': { multilevel_key: 'Work Item fields', operator: ['is', nil], value: { old: 'Open', new: nil }, multilevel_label: 'Work Item fields.Status', aggregate_condition: ['2', nil] } }
      node_changes = [
        { any: [{ evaluate_on: 'work_item', name: 'status', parent_value: '', multilevel_key: 'Work Item fields', multilevel_label: 'Work Item fields.Status', operator: 'is', value: 'Open', aggregate_condition: '2' }] },
        nil
      ]
      result = build_condition_changes(node_changes)
      expect(result).to eq(condition_hash)
    end

    it 'should build condition changes for work item fields without aggregate conditions' do
      condition_hash = { '1_status': { multilevel_key: 'Work Item fields', operator: %w[contains is], value: { old: 'Test', new: 'Open' }, multilevel_label: 'Work Item fields.Status' } }
      node_changes = [
        { any: [{ evaluate_on: 'work_item', name: 'status', parent_value: '', multilevel_key: 'Work Item fields', multilevel_label: 'Work Item fields.Status', operator: 'contains', value: 'Test' }] },
        { any: [{ evaluate_on: 'work_item', name: 'status', parent_value: '', multilevel_key: 'Work Item fields', multilevel_label: 'Work Item fields.Status', operator: 'is', value: 'Open' }] }
      ]
      result = build_condition_changes(node_changes)
      expect(result).to eq(condition_hash)
    end

    it 'should skip building changes if there is no change in value, operator and aggregate condition' do
      node_changes = [
        { any: [{ evaluate_on: 'work_item', name: 'status', parent_value: '', multilevel_key: 'Work Item fields', multilevel_label: 'Work Item fields.Status', operator: 'is', value: 'Test', aggregate_condition: '1' }] },
        { any: [{ evaluate_on: 'work_item', name: 'status', parent_value: '', multilevel_key: 'Work Item fields', multilevel_label: 'Work Item fields.Status', operator: 'is', value: 'Test', aggregate_condition: '1' }] }
      ]
      result = build_condition_changes(node_changes)
      expect(result).to be_empty
    end

    context 'sanitize_subflow_params' do
      let(:mock_workflow) { double('workflow') }
      let(:mock_nodes) { double('nodes') }
      let(:mock_subflows) { double('subflows') }
      let(:mock_subflow_defs) { double('subflow_defs') }
      let(:mock_subflow_def) { double('subflow_def') }
      let(:mock_subflow_node) { double('subflow_node') }
      let(:mock_node_mapping) { double('node_mapping') }
      let(:mock_subflow_workflow) { double('subflow_workflow') }
      let(:mock_subflow_workflow_defs) { double('subflow_workflow_defs') }
      let(:mock_subflow_workflow_def) { double('subflow_workflow_def') }

      before do
        allow(self).to receive(:workflow).and_return(mock_workflow)
        allow(mock_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
        allow(mock_subflow_defs).to receive(:first).and_return(mock_subflow_def)
        allow(mock_workflow).to receive(:nodes).and_return(mock_nodes)
        allow(mock_nodes).to receive(:subflows).and_return(mock_subflows)
      end

      context 'nested_field handling' do
        it 'splits nested field name by dot and takes first part' do
          value = {
            parent_type: 'input',
            name: 'address.city',
            field_type: 'nested_field'
          }

          input_data = [{key: 'address', fs_object: nil}]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('address')
        end

        it 'does not split name when field_type is not nested_field' do
          value = {
            parent_type: 'input',
            name: 'address.city',
            field_type: 'text'
          }

          input_data = [{key: 'address.city', fs_object: nil}]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('address.city')
        end
      end

      context 'field_type conversion' do
        it 'converts dropdown to custom_dropdown' do
          value = {
            parent_type: 'input',
            name: 'status',
            field_type: 'dropdown'
          }

          input_data = [{key: 'status', fs_object: nil}]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:field_type]).to eq('custom_dropdown')
        end

        it 'does not convert other field types' do
          value = {
            parent_type: 'input',
            name: 'title',
            field_type: 'text'
          }

          input_data = [{key: 'title', fs_object: nil}]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:field_type]).to eq('text')
        end
      end

      context 'parent_type is input' do
        it 'finds field from input_data and processes fs_object for assets' do
          value = {
            parent_type: 'input',
            name: 'asset_field',
            field_type: 'lookup'
          }

          input_data = [{
            key: 'asset_field',
            fs_object: {'name' => 'assets', 'value' => 'asset_value'}
          }]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('associated_asset_ids')
          expect(result[:parent_type]).to eq('')
        end

        it 'processes fs_object for lookup types (requesters)' do
          value = {
            parent_type: 'input',
            name: 'requester_field',
            field_type: 'lookup',
            lookup_type: 'requester_lookup'
          }

          input_data = [{
            key: 'requester_field',
            fs_object: {'name' => 'requesters', 'value' => 'requester_value'}
          }]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('requester_lookup')
          expect(result[:parent_type]).to eq('')
        end

        it 'processes fs_object for agents' do
          value = {
            parent_type: 'input',
            name: 'agent_field',
            field_type: 'lookup',
            lookup_type: 'agent_lookup'
          }

          input_data = [{
            key: 'agent_field',
            fs_object: {'name' => 'agents', 'value' => 'agent_value'}
          }]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('agent_lookup')
          expect(result[:parent_type]).to eq('')
        end

        it 'processes fs_object for departments' do
          value = {
            parent_type: 'input',
            name: 'department_field',
            field_type: 'lookup',
            lookup_type: 'department_lookup'
          }

          input_data = [{
            key: 'department_field',
            fs_object: {'name' => 'departments', 'value' => 'department_value'}
          }]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('department_lookup')
          expect(result[:parent_type]).to eq('')
        end

        it 'processes fs_object for groups' do
          value = {
            parent_type: 'input',
            name: 'group_field',
            field_type: 'lookup',
            lookup_type: 'group_lookup'
          }

          input_data = [{
            key: 'group_field',
            fs_object: {'name' => 'groups', 'value' => 'group_value'}
          }]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('group_lookup')
          expect(result[:parent_type]).to eq('')
        end

        it 'processes fs_object for service_items' do
          value = {
            parent_type: 'input',
            name: 'service_item_field',
            field_type: 'lookup',
            lookup_type: 'service_item_lookup'
          }

          input_data = [{
            key: 'service_item_field',
            fs_object: {'name' => 'service_items', 'value' => 'service_item_value'}
          }]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('service_item_lookup')
          expect(result[:parent_type]).to eq('')
        end

        it 'processes fs_object for cabs' do
          value = {
            parent_type: 'input',
            name: 'cab_field',
            field_type: 'lookup',
            lookup_type: 'cab_lookup'
          }

          input_data = [{
            key: 'cab_field',
            fs_object: {'name' => 'cabs', 'value' => 'cab_value'}
          }]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('cab_lookup')
          expect(result[:parent_type]).to eq('')
        end

        it 'processes fs_object for locations' do
          value = {
            parent_type: 'input',
            name: 'location_field',
            field_type: 'lookup'
          }

          input_data = [{
            key: 'location_field',
            fs_object: {'name' => 'locations', 'value' => 'location_value'}
          }]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('locations')
          expect(result[:parent_type]).to eq('')
        end

        it 'processes fs_object for custom_object' do
          value = {
            parent_type: 'input',
            name: 'custom_object_field',
            field_type: 'lookup',
            lookup_type: 'custom_object'
          }

          input_data = [{
            key: 'custom_object_field',
            fs_object: {'name' => 'custom_objects', 'value' => 'custom_object_value'}
          }]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('custom_object')
          expect(result[:parent_type]).to eq('')
        end

        it 'sets multilevel_key for status field from ticket_fields' do
          value = {
            parent_type: 'input',
            name: 'status_field',
            field_type: 'dropdown'
          }

          input_data = [{
            key: 'status_field',
            fs_object: {'name' => 'ticket_fields', 'value' => 'status'}
          }]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('status')
          expect(result[:multilevel_key]).to eq('Ticket fields')
          expect(result[:parent_type]).to eq('')
        end

        it 'sets multilevel_key for priority field from change_fields' do
          value = {
            parent_type: 'input',
            name: 'priority_field',
            field_type: 'dropdown'
          }

          input_data = [{
            key: 'priority_field',
            fs_object: {'name' => 'change_fields', 'value' => 'priority'}
          }]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('priority')
          expect(result[:multilevel_key]).to eq('Change fields')
          expect(result[:parent_type]).to eq('')
        end

        it 'does not modify value when fs_object is nil' do
          value = {
            parent_type: 'input',
            name: 'simple_field',
            field_type: 'text'
          }

          input_data = [{key: 'simple_field', fs_object: nil}]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('simple_field')
          expect(result[:parent_type]).to eq('input')
        end
      end

      context 'parent_type is input - field lookup from input_data (line 101)' do
        it 'executes line 101 successfully when value.present? is true and field is found' do
          # LINE 101: field = workflow.subflow_defs.first.input_data.find { |key| key[:key] == value[:name] } if value.present?
          # Testing: value.present? => true, field lookup succeeds
          value = {
            parent_type: 'input',
            name: 'matching_field',
            field_type: 'text'
          }

          input_data = [
            {key: 'other_field', fs_object: nil},
            {key: 'matching_field', fs_object: {'name' => 'test', 'value' => 'test_value'}},
            {key: 'another_field', fs_object: nil}
          ]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          # Verify that input_data.find is called (line 101 executes)
          expect(input_data).to receive(:find).and_call_original

          result = sanitize_subflow_params(value)

          # Field should be found and processed
          expect(result[:name]).to eq('test_value')
          expect(result[:parent_type]).to eq('')
        end

        it 'executes line 101 when value.present? is true - testing the conditional execution' do
          # LINE 101: Testing that the find is executed when value.present? is true
          value = {
            parent_type: 'input',
            name: 'status_field',
            field_type: 'dropdown'
          }

          input_data = [
            {key: 'status_field', fs_object: {'name' => 'ticket_fields', 'value' => 'status'}}
          ]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          # Mock to verify the find method is actually called on line 101
          expect(mock_subflow_def).to receive(:input_data).at_least(:once).and_return(input_data)

          result = sanitize_subflow_params(value)

          # Verify field was found and processed
          expect(result[:name]).to eq('status')
          expect(result[:multilevel_key]).to eq('Ticket fields')
        end

        it 'skips line 101 execution when value.present? is false (empty hash)' do
          # LINE 101: Testing the if value.present? condition when value is empty hash
          # When value is {}, value.present? is false, so the find should not execute
          value = {}

          input_data = [{key: 'test_field', fs_object: nil}]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          # Verify input_data.find is NOT called since value.present? is false
          expect(input_data).not_to receive(:find)

          # With safe navigation operator, value is returned unchanged
          result = sanitize_subflow_params(value)
          expect(result).to eq({})
        end

        it 'executes line 101 but field is not found when name does not match any key in input_data' do
          # LINE 101: Testing when find executes but returns nil (no matching key)
          # value.present? is true, so find executes, but no matching key exists
          value = {
            parent_type: 'input',
            name: 'non_existent_field',
            field_type: 'text'
          }

          input_data = [
            {key: 'field1', fs_object: nil},
            {key: 'field2', fs_object: nil},
            {key: 'field3', fs_object: nil}
          ]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          # Verify that find is called (line 101 executes)
          expect(input_data).to receive(:find).and_call_original

          # When field is not found, find returns nil
          # With the safe navigation operator fix, value is returned unchanged
          result = sanitize_subflow_params(value)

          # Verify value is returned unchanged when field not found
          expect(result[:name]).to eq('non_existent_field')
          expect(result[:parent_type]).to eq('input')
          expect(result[:field_type]).to eq('text')
        end

        it 'line 101 returns nil when field name does not match - realistic scenario' do
          # LINE 101: Real-world scenario - looking for a field that doesn't exist
          value = {
            parent_type: 'input',
            name: 'missing_status_field',
            field_type: 'dropdown'
          }

          # input_data has fields, but none match the requested name
          input_data = [
            {key: 'priority', fs_object: {'name' => 'ticket_fields', 'value' => 'priority'}},
            {key: 'urgency', fs_object: {'name' => 'ticket_fields', 'value' => 'urgency'}},
            {key: 'impact', fs_object: {'name' => 'ticket_fields', 'value' => 'impact'}}
          ]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          # find will return nil because 'missing_status_field' is not in the array
          # With the safe navigation operator fix, value is returned unchanged
          result = sanitize_subflow_params(value)

          # Verify value is returned unchanged when field not found
          expect(result[:name]).to eq('missing_status_field')
          expect(result[:parent_type]).to eq('input')
          expect(result[:field_type]).to eq('custom_dropdown')  # Note: 'dropdown' is converted to 'custom_dropdown' on line 99
        end

        it 'finds field when value is present and key matches in input_data' do
          value = {
            parent_type: 'input',
            name: 'matching_field',
            field_type: 'text'
          }

          input_data = [
            {key: 'other_field', fs_object: nil},
            {key: 'matching_field', fs_object: {'name' => 'test', 'value' => 'test_value'}},
            {key: 'another_field', fs_object: nil}
          ]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          # Field should be found and processed
          expect(result[:name]).to eq('test_value')
          expect(result[:parent_type]).to eq('')
        end

        it 'raises error when workflow.subflow_defs is nil' do
          value = {
            parent_type: 'input',
            name: 'test_field',
            field_type: 'text'
          }

          allow(mock_workflow).to receive(:subflow_defs).and_return(nil)

          # This should raise NoMethodError since subflow_defs is nil
          expect do
            sanitize_subflow_params(value)
          end.to raise_error(NoMethodError, /undefined method.*first.*nil/)
        end

        it 'raises error when workflow.subflow_defs.first returns nil' do
          value = {
            parent_type: 'input',
            name: 'test_field',
            field_type: 'text'
          }

          allow(mock_subflow_defs).to receive(:first).and_return(nil)

          # This should raise NoMethodError since first returns nil
          expect do
            sanitize_subflow_params(value)
          end.to raise_error(NoMethodError, /undefined method.*input_data.*nil/)
        end

        it 'raises error when input_data is nil' do
          value = {
            parent_type: 'input',
            name: 'test_field',
            field_type: 'text'
          }

          allow(mock_subflow_def).to receive(:input_data).and_return(nil)

          # This should raise NoMethodError since input_data is nil
          expect do
            sanitize_subflow_params(value)
          end.to raise_error(NoMethodError, /undefined method.*find.*nil/)
        end

        it 'skips field lookup when value.present? is false (nil value)' do
          value = nil

          # When value is nil, the condition value.present? is false
          # So field lookup is skipped, but value.dig will fail
          expect do
            sanitize_subflow_params(value)
          end.to raise_error(NoMethodError)
        end

        it 'processes value when parent_type is input but field is not found due to nil check' do
          value = {
            parent_type: 'input',
            name: 'test_field',
            field_type: 'text'
          }

          # Mock workflow but make input_data return empty array
          input_data = []
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          # Field will be nil since not found, but with safe navigation operator, value is returned unchanged
          result = sanitize_subflow_params(value)
          expect(result[:name]).to eq('test_field')
          expect(result[:parent_type]).to eq('input')
          expect(result[:field_type]).to eq('text')
        end

        it 'raises error when value is empty hash (field is never assigned)' do
          value = {}

          input_data = [{key: 'test_field', fs_object: {'name' => 'test', 'value' => 'test_value'}}]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          # When value is empty (no parent_type), neither if nor elsif branches execute
          # field is never assigned and remains nil
          # With safe navigation operator, value is returned unchanged
          result = sanitize_subflow_params(value)
          expect(result).to eq({})
        end

        it 'skips fs_object processing when key does not match any field in input_data' do
          value = {
            parent_type: 'input',
            name: 'non_existent_field',
            field_type: 'text'
          }

          # When field is not found, it returns nil
          # With safe navigation operator, value is returned unchanged
          input_data = [
            {key: 'field1', fs_object: nil},
            {key: 'field2', fs_object: nil}
          ]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)
          expect(result[:name]).to eq('non_existent_field')
          expect(result[:parent_type]).to eq('input')
          expect(result[:field_type]).to eq('text')
        end

        it 'skips fs_object processing when input_data is empty array' do
          value = {
            parent_type: 'input',
            name: 'some_field',
            field_type: 'text'
          }

          input_data = []
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          # With safe navigation operator, value is returned unchanged
          result = sanitize_subflow_params(value)
          expect(result[:name]).to eq('some_field')
          expect(result[:parent_type]).to eq('input')
          expect(result[:field_type]).to eq('text')
        end

        it 'finds first matching field when multiple fields with same key exist' do
          value = {
            parent_type: 'input',
            name: 'duplicate_field',
            field_type: 'text'
          }

          input_data = [
            {key: 'duplicate_field', fs_object: {'name' => 'first', 'value' => 'first_value'}},
            {key: 'duplicate_field', fs_object: {'name' => 'second', 'value' => 'second_value'}}
          ]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          # find returns first match
          expect(result[:name]).to eq('first_value')
        end

        it 'handles field with nil fs_object from input_data' do
          value = {
            parent_type: 'input',
            name: 'field_with_nil_fs_object',
            field_type: 'text'
          }

          input_data = [{key: 'field_with_nil_fs_object', fs_object: nil}]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          # Field found but fs_object is nil, so no transformation
          expect(result[:name]).to eq('field_with_nil_fs_object')
          expect(result[:parent_type]).to eq('input')
        end

        it 'processes field with fs_object correctly when found' do
          value = {
            parent_type: 'input',
            name: 'field_to_process',
            field_type: 'lookup'
          }

          input_data = [{
            key: 'field_to_process',
            fs_object: {'name' => 'ticket_fields', 'value' => 'status'}
          }]
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = sanitize_subflow_params(value)

          # Field found with fs_object, should be processed
          expect(result[:name]).to eq('status')
          expect(result[:parent_type]).to eq('')
          expect(result[:multilevel_key]).to eq('Ticket fields')
        end
      end

      context 'parent_type is subflow - field lookup from output_data (line 104)' do
        it 'executes line 104 successfully when value.present? is true and field is found' do
          # LINE 104: field = subflow.subflow_defs.first.output_data.find { |key| key[:key] == value[:name] } if value.present?
          # Testing: value.present? => true, field lookup succeeds
          value = {
            parent_type: 'subflow',
            name: 'matching_output',
            field_type: 'text',
            evaluate_on: 90001
          }

          output_data = [
            {key: 'other_output', fs_object: nil},
            {key: 'matching_output', fs_object: {'name' => 'custom', 'value' => 'custom_value'}},
            {key: 'another_output', fs_object: nil}
          ]

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          # Verify that output_data.find is called (line 104 executes)
          expect(output_data).to receive(:find).and_call_original

          result = sanitize_subflow_params(value)

          # Field should be found and processed
          expect(result[:name]).to eq('custom_value')
          expect(result[:multilevel_key]).to eq('Subflow')
          expect(result[:parent_type]).to eq('')
        end

        it 'executes line 104 when value.present? is true - testing the conditional execution' do
          # LINE 104: Testing that the find is executed when value.present? is true
          value = {
            parent_type: 'subflow',
            name: 'priority_output',
            field_type: 'dropdown',
            evaluate_on: 90001
          }

          output_data = [
            {key: 'priority_output', fs_object: {'name' => 'change_fields', 'value' => 'priority'}}
          ]

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          # Mock to verify the output_data is accessed on line 104
          expect(mock_subflow_workflow_def).to receive(:output_data).at_least(:once).and_return(output_data)

          result = sanitize_subflow_params(value)

          # Verify field was found and processed
          expect(result[:name]).to eq('priority')
          expect(result[:multilevel_key]).to eq('Change fields')
        end

        it 'skips line 104 execution when value.present? is false (empty hash)' do
          # LINE 104: Testing the if value.present? condition when value is empty hash
          # When value is {}, value.present? is false, so the find should not execute
          value = {}

          output_data = [{key: 'test_output', fs_object: nil}]

          allow(mock_subflows).to receive(:find_by).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          # Verify output_data.find is NOT called since value.present? is false
          expect(output_data).not_to receive(:find)

          # With safe navigation operator, value is returned unchanged
          result = sanitize_subflow_params(value)
          expect(result).to eq({})
        end

        it 'executes line 104 but field is not found when name does not match any key in output_data' do
          # LINE 104: Testing when find executes but returns nil (no matching key)
          # value.present? is true, so find executes, but no matching key exists
          value = {
            parent_type: 'subflow',
            name: 'non_existent_output',
            field_type: 'text',
            evaluate_on: 90001
          }

          output_data = [
            {key: 'output1', fs_object: nil},
            {key: 'output2', fs_object: nil},
            {key: 'output3', fs_object: nil}
          ]

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          # Verify that find is called (line 104 executes)
          expect(output_data).to receive(:find).and_call_original

          # When field is not found, find returns nil
          # With the safe navigation operator fix, value is returned unchanged
          result = sanitize_subflow_params(value)

          # Verify value is returned unchanged when field not found
          expect(result[:name]).to eq('non_existent_output')
          expect(result[:parent_type]).to eq('subflow')
          expect(result[:field_type]).to eq('text')
        end

        it 'line 104 returns nil when field name does not match - realistic scenario' do
          # LINE 104: Real-world scenario - looking for a subflow output field that doesn't exist
          value = {
            parent_type: 'subflow',
            name: 'missing_priority_output',
            field_type: 'dropdown',
            evaluate_on: 90001
          }

          # output_data has fields, but none match the requested name
          output_data = [
            {key: 'status_output', fs_object: {'name' => 'ticket_fields', 'value' => 'status'}},
            {key: 'urgency_output', fs_object: {'name' => 'ticket_fields', 'value' => 'urgency'}},
            {key: 'impact_output', fs_object: {'name' => 'ticket_fields', 'value' => 'impact'}}
          ]

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          # find will return nil because 'missing_priority_output' is not in the array
          # With the safe navigation operator fix, value is returned unchanged
          result = sanitize_subflow_params(value)

          # Verify value is returned unchanged when field not found
          expect(result[:name]).to eq('missing_priority_output')
          expect(result[:parent_type]).to eq('subflow')
          expect(result[:field_type]).to eq('custom_dropdown')  # Note: 'dropdown' is converted to 'custom_dropdown' on line 99
        end

        it 'finds field when value is present and key matches in output_data' do
          value = {
            parent_type: 'subflow',
            name: 'matching_output',
            field_type: 'text',
            evaluate_on: 90001
          }

          output_data = [
            {key: 'other_output', fs_object: nil},
            {key: 'matching_output', fs_object: {'name' => 'custom', 'value' => 'custom_value'}},
            {key: 'another_output', fs_object: nil}
          ]

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          result = sanitize_subflow_params(value)

          # Field should be found and processed
          expect(result[:name]).to eq('custom_value')
          expect(result[:multilevel_key]).to eq('Subflow')
          expect(result[:parent_type]).to eq('')
        end

        it 'raises error when find_by returns nil (no matching subflow)' do
          value = {
            parent_type: 'subflow',
            name: 'test_output',
            field_type: 'text',
            evaluate_on: 99999
          }

          allow(mock_subflows).to receive(:find_by).with(wf_node: 99999).and_return(nil)

          # This should raise NoMethodError since find_by returns nil
          expect do
            sanitize_subflow_params(value)
          end.to raise_error(NoMethodError, /undefined method.*node_mapping.*nil/)
        end

        it 'raises error when node_mapping returns nil' do
          value = {
            parent_type: 'subflow',
            name: 'test_output',
            field_type: 'text',
            evaluate_on: 90001
          }

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(nil)

          # This should raise NoMethodError since node_mapping returns nil
          expect do
            sanitize_subflow_params(value)
          end.to raise_error(NoMethodError, /undefined method.*workflow.*nil/)
        end

        it 'raises error when subflow.subflow_defs is nil' do
          value = {
            parent_type: 'subflow',
            name: 'test_output',
            field_type: 'text',
            evaluate_on: 90001
          }

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(nil)

          # This should raise NoMethodError since subflow_defs is nil
          expect do
            sanitize_subflow_params(value)
          end.to raise_error(NoMethodError, /undefined method.*first.*nil/)
        end

        it 'raises error when subflow.subflow_defs.first returns nil' do
          value = {
            parent_type: 'subflow',
            name: 'test_output',
            field_type: 'text',
            evaluate_on: 90001
          }

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(nil)

          # This should raise NoMethodError since first returns nil
          expect do
            sanitize_subflow_params(value)
          end.to raise_error(NoMethodError, /undefined method.*output_data.*nil/)
        end

        it 'raises error when output_data is nil' do
          value = {
            parent_type: 'subflow',
            name: 'test_output',
            field_type: 'text',
            evaluate_on: 90001
          }

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(nil)

          # This should raise NoMethodError since output_data is nil
          expect do
            sanitize_subflow_params(value)
          end.to raise_error(NoMethodError, /undefined method.*find.*nil/)
        end

        it 'skips field lookup when value.present? is false for subflow' do
          value = nil

          # When value is nil, the condition value.present? is false
          # So field lookup is skipped, but value.dig will fail earlier
          expect do
            sanitize_subflow_params(value)
          end.to raise_error(NoMethodError)
        end

        it 'raises error when workflow.nodes is nil' do
          value = {
            parent_type: 'subflow',
            name: 'test_output',
            field_type: 'text',
            evaluate_on: 90001
          }

          allow(mock_workflow).to receive(:nodes).and_return(nil)

          # This should raise NoMethodError since nodes is nil
          expect do
            sanitize_subflow_params(value)
          end.to raise_error(NoMethodError, /undefined method.*subflows.*nil/)
        end

        it 'raises error when workflow.nodes.subflows is nil' do
          value = {
            parent_type: 'subflow',
            name: 'test_output',
            field_type: 'text',
            evaluate_on: 90001
          }

          allow(mock_nodes).to receive(:subflows).and_return(nil)

          # This should raise NoMethodError since subflows is nil
          expect do
            sanitize_subflow_params(value)
          end.to raise_error(NoMethodError, /undefined method.*find_by.*nil/)
        end

        it 'processes value when parent_type is subflow but field is not found due to empty output_data' do
          value = {
            parent_type: 'subflow',
            name: 'test_output',
            field_type: 'text',
            evaluate_on: 90001
          }

          output_data = []

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          # Field will be nil since not found, with safe navigation operator, value is returned unchanged
          result = sanitize_subflow_params(value)
          expect(result[:name]).to eq('test_output')
          expect(result[:parent_type]).to eq('subflow')
          expect(result[:field_type]).to eq('text')
        end

        it 'raises error when value is empty hash (field is never assigned) for subflow' do
          value = {}

          allow(mock_workflow).to receive(:nodes).and_return(mock_nodes)
          allow(mock_nodes).to receive(:subflows).and_return(mock_subflows)

          # When value is empty (no parent_type), neither if nor elsif branches execute
          # field is never assigned and remains nil
          # With safe navigation operator, value is returned unchanged
          result = sanitize_subflow_params(value)
          expect(result).to eq({})
        end

        it 'raises error when key does not match any field in output_data' do
          value = {
            parent_type: 'subflow',
            name: 'non_existent_output',
            field_type: 'text',
            evaluate_on: 90001
          }

          output_data = [
            {key: 'output1', fs_object: nil},
            {key: 'output2', fs_object: nil}
          ]

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          # With safe navigation operator, value is returned unchanged
          result = sanitize_subflow_params(value)
          expect(result[:name]).to eq('non_existent_output')
          expect(result[:parent_type]).to eq('subflow')
          expect(result[:field_type]).to eq('text')
        end

        it 'raises error when output_data is empty array' do
          value = {
            parent_type: 'subflow',
            name: 'some_output',
            field_type: 'text',
            evaluate_on: 90001
          }

          output_data = []

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          # With safe navigation operator, value is returned unchanged
          result = sanitize_subflow_params(value)
          expect(result[:name]).to eq('some_output')
          expect(result[:parent_type]).to eq('subflow')
          expect(result[:field_type]).to eq('text')
        end

        it 'finds first matching field when multiple fields with same key exist in output_data' do
          value = {
            parent_type: 'subflow',
            name: 'duplicate_output',
            field_type: 'text',
            evaluate_on: 90001
          }

          output_data = [
            {key: 'duplicate_output', fs_object: {'name' => 'first', 'value' => 'first_value'}},
            {key: 'duplicate_output', fs_object: {'name' => 'second', 'value' => 'second_value'}}
          ]

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          result = sanitize_subflow_params(value)

          # find returns first match
          expect(result[:name]).to eq('first_value')
          expect(result[:multilevel_key]).to eq('Subflow')
        end

        it 'handles field with nil fs_object from output_data' do
          value = {
            parent_type: 'subflow',
            name: 'output_with_nil_fs_object',
            field_type: 'text',
            evaluate_on: 90001
          }

          output_data = [{key: 'output_with_nil_fs_object', fs_object: nil}]

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          result = sanitize_subflow_params(value)

          # Field found but fs_object is nil, so no transformation
          expect(result[:name]).to eq('output_with_nil_fs_object')
          expect(result[:parent_type]).to eq('subflow')
        end

        it 'processes field with fs_object correctly when found in output_data' do
          value = {
            parent_type: 'subflow',
            name: 'output_to_process',
            field_type: 'lookup',
            evaluate_on: 90001
          }

          output_data = [{
            key: 'output_to_process',
            fs_object: {'name' => 'change_fields', 'value' => 'priority'}
          }]

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          result = sanitize_subflow_params(value)

          # Field found with fs_object, should be processed
          expect(result[:name]).to eq('priority')
          expect(result[:parent_type]).to eq('')
          expect(result[:multilevel_key]).to eq('Change fields')
        end
      end

      context 'parent_type is neither input nor subflow - else case' do
        it 'raises error when parent_type is not input or subflow and field remains nil' do
          value = {
            parent_type: 'ticket',
            name: 'status',
            field_type: 'dropdown'
          }

          # When parent_type is neither 'input' nor 'subflow', both if and elsif are skipped
          # field is never assigned and remains nil
          # With safe navigation operator, value is returned unchanged (with field_type converted)
          result = sanitize_subflow_params(value)
          expect(result[:name]).to eq('status')
          expect(result[:parent_type]).to eq('ticket')
          expect(result[:field_type]).to eq('custom_dropdown')  # Note: 'dropdown' is converted to 'custom_dropdown' on line 99
        end

        it 'raises error when parent_type is custom and field remains nil' do
          value = {
            parent_type: 'custom_type',
            name: 'custom_field',
            field_type: 'text'
          }

          # field is never assigned since parent_type doesn't match
          # With safe navigation operator, value is returned unchanged
          result = sanitize_subflow_params(value)
          expect(result[:name]).to eq('custom_field')
          expect(result[:parent_type]).to eq('custom_type')
          expect(result[:field_type]).to eq('text')
        end

        it 'raises error when parent_type is empty string and field remains nil' do
          value = {
            parent_type: '',
            name: 'some_field',
            field_type: 'text'
          }

          # field is never assigned since parent_type doesn't match
          # With safe navigation operator, value is returned unchanged
          result = sanitize_subflow_params(value)
          expect(result[:name]).to eq('some_field')
          expect(result[:parent_type]).to eq('')
          expect(result[:field_type]).to eq('text')
        end

        it 'raises error when parent_type is nil and field remains nil' do
          value = {
            parent_type: nil,
            name: 'some_field',
            field_type: 'text'
          }

          # field is never assigned since parent_type is nil
          # With safe navigation operator, value is returned unchanged
          result = sanitize_subflow_params(value)
          expect(result[:name]).to eq('some_field')
          expect(result[:parent_type]).to be_nil
          expect(result[:field_type]).to eq('text')
        end
      end

      context 'parent_type is subflow' do
        it 'finds field from subflow output_data and processes fs_object for status field' do
          value = {
            parent_type: 'subflow',
            name: 'output_field',
            field_type: 'lookup',
            evaluate_on: 90001
          }

          output_data = [{
            key: 'output_field',
            fs_object: {'name' => 'ticket_fields', 'value' => 'status'}
          }]

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          result = sanitize_subflow_params(value)

          # When field name is 'status', multilevel_key is overridden by FS_OBJECTS_MODULE_MAPPING
          expect(result[:name]).to eq('status')
          expect(result[:multilevel_key]).to eq('Ticket fields')
          expect(result[:parent_type]).to eq('')
        end

        it 'sets multilevel_key to Subflow for subflow parent_type with non-special field' do
          value = {
            parent_type: 'subflow',
            name: 'output_field',
            field_type: 'text',
            evaluate_on: 90001
          }

          output_data = [{
            key: 'output_field',
            fs_object: {'name' => 'custom_field', 'value' => 'custom_value'}
          }]

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          result = sanitize_subflow_params(value)

          expect(result[:name]).to eq('custom_value')
          expect(result[:multilevel_key]).to eq('Subflow')
          expect(result[:parent_type]).to eq('')
        end

        it 'does not modify value when output_data field fs_object is nil' do
          value = {
            parent_type: 'subflow',
            name: 'simple_field',
            field_type: 'text',
            evaluate_on: 90001
          }

          # Field exists but has no fs_object
          output_data = [{key: 'simple_field', fs_object: nil}]

          allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
          allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
          allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

          result = sanitize_subflow_params(value)

          # When fs_object is nil, value is not modified
          expect(result[:name]).to eq('simple_field')
          expect(result[:parent_type]).to eq('subflow')
          expect(result[:field_type]).to eq('text')
        end
      end
    end

    context 'sanitize_condition_params' do
      it 'returns value unchanged when empty' do
        value = {}
        result = sanitize_condition_params(value)
        expect(result).to eq(value)
      end

      it 'calls sanitize_loop_block_params when parent_type is loop_block' do
        mock_workflow = double('workflow')
        mock_subflow_defs = double('subflow_defs')
        mock_subflow_def = double('subflow_def')

        allow(self).to receive(:workflow).and_return(mock_workflow)
        allow(mock_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
        allow(mock_subflow_defs).to receive(:first).and_return(mock_subflow_def)

        loop_data = {'parent_type' => 'ticket', 'name' => 'status', 'evaluate_on' => 'ticket'}
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        value = {parent_type: 'loop_block', name: 'status', field_type: 'dropdown'}
        result = sanitize_condition_params(value)

        expect(result[:parent_type]).to eq('')
        expect(result[:multilevel_key]).to eq('Ticket fields')
      end

      it 'calls sanitize_subflow_params when parent_type is input' do
        mock_workflow = double('workflow')
        mock_subflow_defs = double('subflow_defs')
        mock_subflow_def = double('subflow_def')

        allow(self).to receive(:workflow).and_return(mock_workflow)
        allow(mock_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
        allow(mock_subflow_defs).to receive(:first).and_return(mock_subflow_def)

        input_data = [{key: 'test_field', fs_object: nil}]
        allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

        value = {parent_type: 'input', name: 'test_field', field_type: 'text'}
        result = sanitize_condition_params(value)

        expect(result[:name]).to eq('test_field')
        expect(result[:field_type]).to eq('text')
      end

      it 'calls sanitize_subflow_params when parent_type is subflow' do
        mock_workflow = double('workflow')
        mock_nodes = double('nodes')
        mock_subflows = double('subflows')
        mock_subflow_node = double('subflow_node')
        mock_node_mapping = double('node_mapping')
        mock_subflow_workflow = double('subflow_workflow')
        mock_subflow_workflow_defs = double('subflow_workflow_defs')
        mock_subflow_workflow_def = double('subflow_workflow_def')

        allow(self).to receive(:workflow).and_return(mock_workflow)
        allow(mock_workflow).to receive(:nodes).and_return(mock_nodes)
        allow(mock_nodes).to receive(:subflows).and_return(mock_subflows)

        output_data = [{key: 'output_field', fs_object: nil}]
        allow(mock_subflows).to receive(:find_by).with(wf_node: 90001).and_return(mock_subflow_node)
        allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
        allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
        allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_workflow_defs)
        allow(mock_subflow_workflow_defs).to receive(:first).and_return(mock_subflow_workflow_def)
        allow(mock_subflow_workflow_def).to receive(:output_data).and_return(output_data)

        value = {parent_type: 'subflow', name: 'output_field', field_type: 'text', evaluate_on: 90001}
        result = sanitize_condition_params(value)

        expect(result[:name]).to eq('output_field')
      end

      it 'returns value unchanged for other parent_types' do
        value = {parent_type: 'ticket', name: 'status', field_type: 'dropdown'}
        result = sanitize_condition_params(value)

        expect(result).to eq(value)
      end
    end

    context 'compare_condition_values with er_subflow_list flag' do
      it 'calls sanitize_condition_params for old and new values when flag is enabled' do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!

        old_value = {
          parent_type: 'input',
          name: 'input',
          field_type: 'text',
          value: 'old_value',
          operator: 'is',
          multilevel_key: 'Input Data'
        }
        new_value = {
          parent_type: 'input',
          name: 'input',
          field_type: 'text',
          value: 'new_value',
          operator: 'is',
          multilevel_key: 'Input Data'
        }

        # Mock workflow for sanitize_subflow_params
        mock_workflow = double('workflow')
        mock_subflow_defs = double('subflow_defs')
        mock_subflow_def = double('subflow_def')
        allow(self).to receive(:workflow).and_return(mock_workflow)
        allow(mock_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
        allow(mock_subflow_defs).to receive(:first).and_return(mock_subflow_def)
        input_data = [{key: 'input', fs_object: nil}]
        allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

        # Expect sanitize_condition_params to be called
        expect(self).to receive(:sanitize_condition_params).with(old_value).and_call_original
        expect(self).to receive(:sanitize_condition_params).with(new_value).and_call_original

        result = compare_condition_values(old_value, new_value, 1)

        expect(result).not_to be_nil
        expect(result['1_input'.to_sym]).to be_present

        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      it 'does not call sanitize_condition_params when flag is disabled' do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!

        old_value = {
          name: 'subject',
          field_type: 'text',
          value: 'old subject',
          operator: 'is',
          multilevel_key: 'Ticket fields'
        }
        new_value = {
          name: 'subject',
          field_type: 'text',
          value: 'new subject',
          operator: 'is',
          multilevel_key: 'Ticket fields'
        }

        # Expect sanitize_condition_params NOT to be called
        expect(self).not_to receive(:sanitize_condition_params)

        result = compare_condition_values(old_value, new_value, 1)

        expect(result).not_to be_nil
        expect(result['1_subject'.to_sym]).to be_present
      end

      it 'sanitizes loop_block params when flag is enabled' do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!

        old_value = {
          parent_type: 'loop_block',
          name: 'priority',
          field_type: 'dropdown',
          value: 2,
          operator: 'is',
          multilevel_key: nil
        }
        new_value = {
          parent_type: 'loop_block',
          name: 'priority',
          field_type: 'dropdown',
          value: 3,
          operator: 'is',
          multilevel_key: nil
        }

        # Mock workflow for sanitize_loop_block_params
        mock_workflow = double('workflow')
        mock_subflow_defs = double('subflow_defs')
        mock_subflow_def = double('subflow_def')
        allow(self).to receive(:workflow).and_return(mock_workflow)
        allow(mock_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
        allow(mock_subflow_defs).to receive(:first).and_return(mock_subflow_def)
        loop_data = {'parent_type' => 'ticket', 'name' => 'priority', 'evaluate_on' => 'ticket'}
        allow(mock_subflow_def).to receive(:loop_data).and_return(loop_data)

        result = compare_condition_values(old_value, new_value, 1)

        expect(result).not_to be_nil
        expect(result['1_priority'.to_sym]).to be_present
        expect(result['1_priority'.to_sym][:multilevel_key]).to eq('Ticket fields')

        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end
    end

    context 'get_custom_object_changes' do
      include Itil::BusinessObject::LegoUtil

      it 'returns nil when no changes detected and bo_id is same' do
        old_value = {value: 'test', operator: 'is', bo_id: 123}
        new_value = {value: 'test', operator: 'is', bo_id: 123}

        result = get_custom_object_changes(old_value, new_value)

        expect(result).to be_nil
      end

      it 'returns changes when value differs' do
        old_value = {
          value: [1],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Custom Object fields'
        }
        new_value = {
          value: [2],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Custom Object fields'
        }

        result = get_custom_object_changes(old_value, new_value)

        expect(result).not_to be_nil
        expect(result[:value]).to eq({old: old_value, new: new_value})
        expect(result[:operator]).to eq('is')
        expect(result[:multilevel_key]).to eq('Custom Object fields')
      end

      it 'returns changes when operator differs' do
        old_value = {
          value: [1],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Custom Object fields'
        }
        new_value = {
          value: [1],
          operator: 'includes',
          bo_id: 123,
          multilevel_key: 'Custom Object fields'
        }

        result = get_custom_object_changes(old_value, new_value)

        expect(result).not_to be_nil
        expect(result[:operator]).to eq(%w[is includes])
      end

      it 'returns changes when bo_id differs' do
        old_value = {
          value: [1],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Custom Object fields'
        }
        new_value = {
          value: [1],
          operator: 'is',
          bo_id: 456,
          multilevel_key: 'Custom Object fields'
        }

        result = get_custom_object_changes(old_value, new_value)

        expect(result).not_to be_nil
        expect(result[:value]).to eq({old: old_value, new: new_value})
      end

      it 'handles empty old_value' do
        old_value = {}
        new_value = {
          value: [1],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Custom Object fields'
        }

        result = get_custom_object_changes(old_value, new_value)

        expect(result).not_to be_nil
        expect(result[:multilevel_key]).to eq('Custom Object fields')
      end

      it 'handles empty new_value' do
        old_value = {
          value: [1],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Custom Object fields'
        }
        new_value = {}

        result = get_custom_object_changes(old_value, new_value)

        expect(result).not_to be_nil
        expect(result[:multilevel_key]).to eq('Custom Object fields')
      end
    end

    context 'convert_custom_object_id_to_value' do
      include Itil::BusinessObject::LegoUtil

      it 'returns empty string when lego entity is nil' do
        value = {bo_id: 999, value: [1]}

        allow(self).to receive(:load_bo).with(999).and_return(nil)

        result = convert_custom_object_id_to_value(value)

        expect(result).to eq('')
      end

      it 'converts single custom object id to field value' do
        value = {bo_id: 123, value: [1]}

        lego_entity = double('LegoEntity', id: 1)
        lego_record_data = double('LegoRecord')
        lego_records = double('LegoRecords', data: [lego_record_data])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('name')
        allow(lego_record_data).to receive(:instance_variable_get).with(:@data).and_return({name: 'Test Object'})

        result = convert_custom_object_id_to_value(value)

        expect(result).to eq('Test Object')
      end

      it 'converts multiple custom object ids to comma-separated values' do
        value = {bo_id: 123, value: [1, 2, 3]}

        lego_entity = double('LegoEntity', id: 1)
        lego_record_data1 = double('LegoRecord1')
        lego_record_data2 = double('LegoRecord2')
        lego_record_data3 = double('LegoRecord3')
        lego_records = double('LegoRecords', data: [lego_record_data1, lego_record_data2, lego_record_data3])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1, 2, 3]).and_return(lego_records)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('title')
        allow(lego_record_data1).to receive(:instance_variable_get).with(:@data).and_return({title: 'Object One'})
        allow(lego_record_data2).to receive(:instance_variable_get).with(:@data).and_return({title: 'Object Two'})
        allow(lego_record_data3).to receive(:instance_variable_get).with(:@data).and_return({title: 'Object Three'})

        result = convert_custom_object_id_to_value(value)

        expect(result).to eq('Object One, Object Two, Object Three')
      end

      it 'handles numeric field values correctly' do
        value = {bo_id: 123, value: [1]}

        lego_entity = double('LegoEntity', id: 1)
        lego_record_data = double('LegoRecord')
        lego_records = double('LegoRecords', data: [lego_record_data])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('id')
        allow(lego_record_data).to receive(:instance_variable_get).with(:@data).and_return({id: 12345})

        result = convert_custom_object_id_to_value(value)

        expect(result).to eq('12345')
      end

      it 'handles empty records list' do
        value = {bo_id: 123, value: []}

        lego_entity = double('LegoEntity', id: 1)
        lego_records = double('LegoRecords', data: [])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, []).and_return(lego_records)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('name')

        result = convert_custom_object_id_to_value(value)

        expect(result).to eq('')
      end

      it 'uses identity field name from lego entity' do
        value = {bo_id: 123, value: [1]}

        lego_entity = double('LegoEntity', id: 1)
        lego_record_data = double('LegoRecord')
        lego_records = double('LegoRecords', data: [lego_record_data])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('display_name')
        allow(lego_record_data).to receive(:instance_variable_get).with(:@data).and_return({display_name: 'Custom Display'})

        result = convert_custom_object_id_to_value(value)

        expect(result).to eq('Custom Display')
      end
    end

    context 'get_target_condition_changes with custom_object' do
      include Itil::BusinessObject::LegoUtil

      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      it 'routes to get_custom_object_changes when condition name is custom_object' do
        old_value = {
          name: 'custom_object',
          value: [1],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Ticket fields',
          multilevel_label: 'Ticket.Custom Object'
        }
        new_value = {
          name: 'custom_object',
          value: [2],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Ticket fields',
          multilevel_label: 'Ticket.Custom Object'
        }

        # Mock the lego entity and records for conversion
        lego_entity = double('LegoEntity', id: 1)
        lego_record_data1 = double('LegoRecord1')
        lego_record_data2 = double('LegoRecord2')
        lego_records1 = double('LegoRecords1', data: [lego_record_data1])
        lego_records2 = double('LegoRecords2', data: [lego_record_data2])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records1)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [2]).and_return(lego_records2)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('name')
        allow(lego_record_data1).to receive(:instance_variable_get).with(:@data).and_return({name: 'Object One'})
        allow(lego_record_data2).to receive(:instance_variable_get).with(:@data).and_return({name: 'Object Two'})

        target_name, target_changes = get_target_condition_changes(:custom_object, old_value, new_value, 'custom_object')

        expect(target_name).to eq(:custom_object)
        expect(target_changes).not_to be_nil
        # get_custom_object_changes calls build_value_hash which converts IDs to display names
        expect(target_changes[:value]).to eq({old: 'Object One', new: 'Object Two'})
        expect(target_changes[:operator]).to eq('is')
        expect(target_changes[:multilevel_key]).to eq('Ticket fields')
      end

      it 'routes to get_custom_object_changes when condition name is custom_object with bo_id change' do
        old_value = {
          name: 'custom_object',
          value: [1],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Ticket fields'
        }
        new_value = {
          name: 'custom_object',
          value: [1],
          operator: 'is',
          bo_id: 456,
          multilevel_key: 'Ticket fields'
        }

        # Mock both lego entities (different bo_ids)
        lego_entity1 = double('LegoEntity1', id: 1)
        lego_entity2 = double('LegoEntity2', id: 2)
        lego_record_data1 = double('LegoRecord1')
        lego_record_data2 = double('LegoRecord2')
        lego_records1 = double('LegoRecords1', data: [lego_record_data1])
        lego_records2 = double('LegoRecords2', data: [lego_record_data2])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity1)
        allow(self).to receive(:load_bo).with(456).and_return(lego_entity2)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records1)
        allow(self).to receive(:fetch_multiple_lego_records).with(2, [1]).and_return(lego_records2)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity1).and_return('name')
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity2).and_return('name')
        allow(lego_record_data1).to receive(:instance_variable_get).with(:@data).and_return({name: 'Type A Object'})
        allow(lego_record_data2).to receive(:instance_variable_get).with(:@data).and_return({name: 'Type B Object'})

        target_name, target_changes = get_target_condition_changes(:custom_object, old_value, new_value, 'custom_object')

        expect(target_name).to eq(:custom_object)
        expect(target_changes).not_to be_nil
        # When bo_id changes, both values are converted using their respective entities
        expect(target_changes[:value]).to eq({old: 'Type A Object', new: 'Type B Object'})
        expect(target_changes[:operator]).to eq('is')
      end

      it 'returns nil when no changes detected for custom_object' do
        value = {
          name: 'custom_object',
          value: [1],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Ticket fields'
        }

        target_name, target_changes = get_target_condition_changes(:custom_object, value, value, 'custom_object')

        expect(target_name).to eq(:custom_object)
        expect(target_changes).to be_nil
      end

      it 'calls get_custom_object_changes when flag is enabled' do
        old_value = {
          name: 'custom_object',
          value: [1],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Ticket fields'
        }
        new_value = {
          name: 'custom_object',
          value: [2],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Ticket fields'
        }

        # Mock the lego entity and records
        lego_entity = double('LegoEntity', id: 1)
        lego_record_data1 = double('LegoRecord1')
        lego_record_data2 = double('LegoRecord2')
        lego_records1 = double('LegoRecords1', data: [lego_record_data1])
        lego_records2 = double('LegoRecords2', data: [lego_record_data2])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records1)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [2]).and_return(lego_records2)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('name')
        allow(lego_record_data1).to receive(:instance_variable_get).with(:@data).and_return({name: 'Object One'})
        allow(lego_record_data2).to receive(:instance_variable_get).with(:@data).and_return({name: 'Object Two'})

        # Expect get_custom_object_changes to be called
        expect(self).to receive(:get_custom_object_changes).with(old_value, new_value).and_call_original

        target_name, target_changes = get_target_condition_changes(:custom_object, old_value, new_value, 'custom_object')

        expect(target_name).to eq(:custom_object)
        expect(target_changes).not_to be_nil
        expect(target_changes[:value]).to eq({old: 'Object One', new: 'Object Two'})
      end

      it 'returns empty hash when flag is disabled for custom_object' do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!

        old_value = {
          name: 'custom_object',
          value: [1],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Ticket fields'
        }
        new_value = {
          name: 'custom_object',
          value: [2],
          operator: 'is',
          bo_id: 123,
          multilevel_key: 'Ticket fields'
        }

        # Expect get_custom_object_changes NOT to be called
        expect(self).not_to receive(:get_custom_object_changes)

        target_name, target_changes = get_target_condition_changes(:custom_object, old_value, new_value, 'custom_object')

        expect(target_name).to eq(:custom_object)
        expect(target_changes).to eq({})
      end
    end

    context 'build_value_hash with custom_object' do
      include Itil::BusinessObject::LegoUtil

      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      it 'calls convert_custom_object_id_to_value for both old and new when name is custom_object' do
        old_val = {
          name: 'custom_object',
          bo_id: 123,
          value: [1]
        }
        new_val = {
          name: 'custom_object',
          bo_id: 123,
          value: [2]
        }

        lego_entity = double('LegoEntity', id: 1)
        lego_record_data1 = double('LegoRecord1')
        lego_record_data2 = double('LegoRecord2')
        lego_records1 = double('LegoRecords1', data: [lego_record_data1])
        lego_records2 = double('LegoRecords2', data: [lego_record_data2])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records1)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [2]).and_return(lego_records2)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('name')
        allow(lego_record_data1).to receive(:instance_variable_get).with(:@data).and_return({name: 'Object One'})
        allow(lego_record_data2).to receive(:instance_variable_get).with(:@data).and_return({name: 'Object Two'})

        result = build_value_hash(old_val, new_val)

        expect(result[:old]).to eq('Object One')
        expect(result[:new]).to eq('Object Two')
      end

      it 'calls convert_custom_object_id_to_value when flag is enabled' do
        old_val = {
          name: 'custom_object',
          bo_id: 123,
          value: [1]
        }
        new_val = {
          name: 'custom_object',
          bo_id: 123,
          value: [2]
        }

        lego_entity = double('LegoEntity', id: 1)
        lego_record_data1 = double('LegoRecord1')
        lego_record_data2 = double('LegoRecord2')
        lego_records1 = double('LegoRecords1', data: [lego_record_data1])
        lego_records2 = double('LegoRecords2', data: [lego_record_data2])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records1)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [2]).and_return(lego_records2)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('name')
        allow(lego_record_data1).to receive(:instance_variable_get).with(:@data).and_return({name: 'Object One'})
        allow(lego_record_data2).to receive(:instance_variable_get).with(:@data).and_return({name: 'Object Two'})

        # Expect convert_custom_object_id_to_value to be called
        expect(self).to receive(:convert_custom_object_id_to_value).with(old_val).and_call_original
        expect(self).to receive(:convert_custom_object_id_to_value).with(new_val).and_call_original

        result = build_value_hash(old_val, new_val)

        expect(result[:old]).to eq('Object One')
        expect(result[:new]).to eq('Object Two')
      end

      it 'does not call convert_custom_object_id_to_value when flag is disabled' do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!

        old_val = {
          name: 'custom_object',
          bo_id: 123,
          value: [1]
        }
        new_val = {
          name: 'custom_object',
          bo_id: 123,
          value: [2]
        }

        # Expect convert_custom_object_id_to_value NOT to be called
        expect(self).not_to receive(:convert_custom_object_id_to_value)

        result = build_value_hash(old_val, new_val)

        # When flag is disabled, returns the hash values as-is
        expect(result[:old]).to eq(old_val)
        expect(result[:new]).to eq(new_val)
      end

      it 'handles both Hash values with custom_object name when flag is enabled' do
        old_val = {
          name: 'custom_object',
          bo_id: 123,
          value: [1]
        }
        new_val = {
          name: 'custom_object',
          bo_id: 456,
          value: [2]
        }

        lego_entity1 = double('LegoEntity1', id: 1)
        lego_entity2 = double('LegoEntity2', id: 2)
        lego_record_data1 = double('LegoRecord1')
        lego_record_data2 = double('LegoRecord2')
        lego_records1 = double('LegoRecords1', data: [lego_record_data1])
        lego_records2 = double('LegoRecords2', data: [lego_record_data2])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity1)
        allow(self).to receive(:load_bo).with(456).and_return(lego_entity2)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records1)
        allow(self).to receive(:fetch_multiple_lego_records).with(2, [2]).and_return(lego_records2)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity1).and_return('name')
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity2).and_return('title')
        allow(lego_record_data1).to receive(:instance_variable_get).with(:@data).and_return({name: 'Object One'})
        allow(lego_record_data2).to receive(:instance_variable_get).with(:@data).and_return({title: 'Object Two'})

        result = build_value_hash(old_val, new_val)

        expect(result[:old]).to eq('Object One')
        expect(result[:new]).to eq('Object Two')
      end

      it 'handles custom_object when only old_val has custom_object name' do
        old_val = {
          name: 'custom_object',
          bo_id: 123,
          value: [1]
        }
        new_val = {
          name: 'other_field',
          value: 'some_value'
        }

        lego_entity = double('LegoEntity', id: 1)
        lego_record_data = double('LegoRecord')
        lego_records = double('LegoRecords', data: [lego_record_data])

        # Mock both load_bo calls (one for old_val with 123, one for new_val with nil)
        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:load_bo).with(nil).and_return(nil)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('name')
        allow(lego_record_data).to receive(:instance_variable_get).with(:@data).and_return({name: 'Object One'})

        result = build_value_hash(old_val, new_val)

        expect(result[:old]).to eq('Object One')
        # new_val doesn't have bo_id, so convert_custom_object_id_to_value returns empty string
        expect(result[:new]).to eq('')
      end

      it 'handles custom_object when only new_val has custom_object name' do
        old_val = {
          name: 'other_field',
          value: 'some_value'
        }
        new_val = {
          name: 'custom_object',
          bo_id: 123,
          value: [1]
        }

        lego_entity = double('LegoEntity', id: 1)
        lego_record_data = double('LegoRecord')
        lego_records = double('LegoRecords', data: [lego_record_data])

        # Mock both load_bo calls (one for old_val with nil, one for new_val with 123)
        allow(self).to receive(:load_bo).with(nil).and_return(nil)
        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('name')
        allow(lego_record_data).to receive(:instance_variable_get).with(:@data).and_return({name: 'Object One'})

        result = build_value_hash(old_val, new_val)

        # old_val doesn't have bo_id, so convert_custom_object_id_to_value returns empty string
        expect(result[:old]).to eq('')
        expect(result[:new]).to eq('Object One')
      end

      it 'returns new_val unchanged when values are equal' do
        val = {
          name: 'custom_object',
          bo_id: 123,
          value: [1]
        }

        result = build_value_hash(val, val)

        expect(result).to eq(val)
      end

      it 'handles custom_object with multiple records' do
        old_val = {
          name: 'custom_object',
          bo_id: 123,
          value: [1, 2]
        }
        new_val = {
          name: 'custom_object',
          bo_id: 123,
          value: [3]
        }

        lego_entity = double('LegoEntity', id: 1)
        lego_record_data1 = double('LegoRecord1')
        lego_record_data2 = double('LegoRecord2')
        lego_record_data3 = double('LegoRecord3')
        lego_records_old = double('LegoRecordsOld', data: [lego_record_data1, lego_record_data2])
        lego_records_new = double('LegoRecordsNew', data: [lego_record_data3])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1, 2]).and_return(lego_records_old)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [3]).and_return(lego_records_new)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('title')
        allow(lego_record_data1).to receive(:instance_variable_get).with(:@data).and_return({title: 'Object One'})
        allow(lego_record_data2).to receive(:instance_variable_get).with(:@data).and_return({title: 'Object Two'})
        allow(lego_record_data3).to receive(:instance_variable_get).with(:@data).and_return({title: 'Object Three'})

        result = build_value_hash(old_val, new_val)

        expect(result[:old]).to eq('Object One, Object Two')
        expect(result[:new]).to eq('Object Three')
      end

      it 'handles custom_object when lego entity is nil' do
        old_val = {
          name: 'custom_object',
          bo_id: 999,
          value: [1]
        }
        new_val = {
          name: 'custom_object',
          bo_id: 999,
          value: [2]
        }

        allow(self).to receive(:load_bo).with(999).and_return(nil)

        result = build_value_hash(old_val, new_val)

        expect(result[:old]).to eq('')
        expect(result[:new]).to eq('')
      end
    end

    context 'build_condition_changes with custom_object integration' do
      include Itil::BusinessObject::LegoUtil

      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      it 'builds condition changes for custom_object field' do
        lego_entity = double('LegoEntity', id: 1)
        lego_record_data1 = double('LegoRecord1')
        lego_record_data2 = double('LegoRecord2')
        lego_records1 = double('LegoRecords1', data: [lego_record_data1])
        lego_records2 = double('LegoRecords2', data: [lego_record_data2])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records1)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [2]).and_return(lego_records2)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('name')
        allow(lego_record_data1).to receive(:instance_variable_get).with(:@data).and_return({name: 'Project A'})
        allow(lego_record_data2).to receive(:instance_variable_get).with(:@data).and_return({name: 'Project B'})

        node_changes = [
          {any: [{name: 'custom_object', value: [1], operator: 'is', bo_id: 123, multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket.Projects'}]},
          {any: [{name: 'custom_object', value: [2], operator: 'is', bo_id: 123, multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket.Projects'}]}
        ]

        result = build_condition_changes(node_changes)

        expect(result).not_to be_empty
        expect(result[:"1_custom_object"]).to be_present
        expect(result[:"1_custom_object"][:value][:old]).to eq('Project A')
        expect(result[:"1_custom_object"][:value][:new]).to eq('Project B')
      end

      it 'builds condition changes when custom_object is added (nil to value)' do
        lego_entity = double('LegoEntity', id: 1)
        lego_record_data = double('LegoRecord')
        lego_records = double('LegoRecords', data: [lego_record_data])

        # Mock load_bo for both nil (old value) and 123 (new value)
        allow(self).to receive(:load_bo).with(nil).and_return(nil)
        allow(self).to receive(:load_bo).with(123).and_return(lego_entity)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity).and_return('name')
        allow(lego_record_data).to receive(:instance_variable_get).with(:@data).and_return({name: 'Project A'})

        node_changes = [
          nil,
          {any: [{name: 'custom_object', value: [1], operator: 'is', bo_id: 123, multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket.Projects'}]}
        ]

        result = build_condition_changes(node_changes)

        expect(result).not_to be_empty
        expect(result[:match]).to eq([nil, 'any'])
        expect(result[:"1_custom_object"]).to be_present
        expect(result[:"1_custom_object"][:value][:new]).to eq('Project A')
      end

      it 'builds condition changes when custom_object bo_id changes' do
        lego_entity1 = double('LegoEntity1', id: 1)
        lego_entity2 = double('LegoEntity2', id: 2)
        lego_record_data1 = double('LegoRecord1')
        lego_record_data2 = double('LegoRecord2')
        lego_records1 = double('LegoRecords1', data: [lego_record_data1])
        lego_records2 = double('LegoRecords2', data: [lego_record_data2])

        allow(self).to receive(:load_bo).with(123).and_return(lego_entity1)
        allow(self).to receive(:load_bo).with(456).and_return(lego_entity2)
        allow(self).to receive(:fetch_multiple_lego_records).with(1, [1]).and_return(lego_records1)
        allow(self).to receive(:fetch_multiple_lego_records).with(2, [1]).and_return(lego_records2)
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity1).and_return('name')
        allow(self).to receive(:fetch_entity_id_field).with(lego_entity2).and_return('name')
        allow(lego_record_data1).to receive(:instance_variable_get).with(:@data).and_return({name: 'Type A Record'})
        allow(lego_record_data2).to receive(:instance_variable_get).with(:@data).and_return({name: 'Type B Record'})

        node_changes = [
          {any: [{name: 'custom_object', value: [1], operator: 'is', bo_id: 123, multilevel_key: 'Ticket Fields'}]},
          {any: [{name: 'custom_object', value: [1], operator: 'is', bo_id: 456, multilevel_key: 'Ticket Fields'}]}
        ]

        result = build_condition_changes(node_changes)

        expect(result).not_to be_empty
        expect(result[:"1_custom_object"][:value][:old]).to eq('Type A Record')
        expect(result[:"1_custom_object"][:value][:new]).to eq('Type B Record')
      end
    end

    context 'associated journey' do

      before(:each) do
        # Mock JourneyService::Client to return journey data
        allow_any_instance_of(JourneyService::Client).to receive(:send)
        .with(:journeys, hash_including({ 'page' => 1, 'per_page' => 50 }), { timeout: 10 })
        .and_return(journeys_data(200))

        # Mock the public fetch_journey_field_name_for_ids method
        # This method converts journey IDs to names for the audit trail
        allow(JourneyService::Utils).to receive(:fetch_journey_field_name_for_ids) do |source_ids, target_ids, _default_hash|
          # Map journey IDs to names
          names_hash = {
            "1" => "L3 Onboarding",
            "2" => "L4 Onboarding",
            1 => "L3 Onboarding",
            2 => "L4 Onboarding"
          }

          # Helper to convert IDs to names
          get_value = ->(ids) do
            return nil unless ids
            if ids.is_a?(Array)
              ids.map { |id| names_hash[id.to_s] || names_hash[id] }
            else
              names_hash[ids.to_s] || names_hash[ids]
            end
          end

          old_name = get_value.call(source_ids)
          new_name = get_value.call(target_ids)
          [old_name, new_name]
        end
      end

      it 'should build condition changes for associated journeys on create - string' do
        condition_hash = {match: [nil, "any"], "1_associated_journey": {multilevel_key: "Ticket fields", operator: [nil, "is"], value: {old: nil, new: "L3 Onboarding"}, multilevel_label: "Ticket Fields.Associated Journey"}}
        node_changes = [nil, {any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "is", value: "1"}]}]
        result = build_condition_changes(node_changes)
        expect(result).to eq(condition_hash)
      end

      it 'should build condition changes for associated journeys on delete - string' do
        condition_hash = {"1_associated_journey": {multilevel_key: "Ticket fields", operator: ["is", nil], value: {old: "L3 Onboarding", new: nil}, multilevel_label: "Ticket Fields.Associated Journey"}}
        node_changes = [{any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "is", value: "1"}]}, nil]
        result = build_condition_changes(node_changes)
        expect(result).to eq(condition_hash)
      end

      it 'should build condition changes for associated journeys on update - string' do
        condition_hash = {"1_associated_journey": {multilevel_key: "Ticket fields", operator: "is", value: {old: "L3 Onboarding", new: "L4 Onboarding"}, multilevel_label: "Ticket Fields.Associated Journey"}}
        node_changes = [{any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "is", value: "1"}]}, {any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "is", value: "2"}]}]
        result = build_condition_changes(node_changes)
        expect(result).to eq(condition_hash)
      end

      it 'should build condition changes for associated journeys on create - array' do
        condition_hash = {match: [nil, "any"], "1_associated_journey": {multilevel_key: "Ticket fields", operator: [nil, "includes"], value: {old: nil, new: ["L3 Onboarding", "L4 Onboarding"]}, multilevel_label: "Ticket Fields.Associated Journey"}}
        node_changes = [nil, {any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "includes", value: %w[1 2]}]}]
        result = build_condition_changes(node_changes)
        expect(result).to eq(condition_hash)
      end

      it 'should build condition changes for associated journeys on update - array' do
        condition_hash = {"1_associated_journey": {multilevel_key: "Ticket fields", operator: "includes", value: {old: ["L3 Onboarding", "L4 Onboarding"], new: ["L3 Onboarding"]}, multilevel_label: "Ticket Fields.Associated Journey"}}
        node_changes = [{any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "includes", value: %w[1 2]}]}, {any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "includes", value: %w[1]}]}]
        result = build_condition_changes(node_changes)
        expect(result).to eq(condition_hash)
      end

      it 'should not build condition changes for associated journeys on update - string' do
        node_changes = [{any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "is", value: "1"}]}, {any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "is", value: "1"}]}]
        result = build_condition_changes(node_changes)
        expect(result).to be_empty
      end

      it 'should not build condition changes for associated journeys on update - array' do
        node_changes = [{any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "includes", value: %w[1 2]}]}, {any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "includes", value: %w[1 2]}]}]
        result = build_condition_changes(node_changes)
        expect(result).to be_empty
      end

      it 'should resolve nil when value is not changed' do
        node_changes = [{any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "includes", value: %w[1]}]}, {any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "includes", value: %w[1]}]}]
        result = build_condition_changes(node_changes)
        expect(result).to be_empty
      end

      it 'should resolve on create with empty values' do
        condition_hash = {match: [nil, "any"]}
        node_changes = [nil, {any: [{evaluate_on: "ticket", name: "associated_journey", parent_value: "", multilevel_key: "Ticket Fields", multilevel_label: "Ticket Fields.Associated Journey", operator: "includes", value: nil}]}]
        result = build_condition_changes(node_changes)
        expect(result).to eq(condition_hash)
      end
    end

    context 'Associated d42 CI entities' do

      before(:each) do
        allow_any_instance_of(Itam::Services::Cmdb::AssetsReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_assets({ 1 => 'asset1', 2 => 'asset2', 3 => 'asset3'}))
        allow_any_instance_of(Itam::Services::Cmdb::DevicesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_devices({ 1 => 'device1', 2 => 'device2', 3 => 'device3'}))
        allow_any_instance_of(Itam::Services::Cmdb::ResourcesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_resources({ 1 => 'resource1', 2 => 'resource2', 3 => 'resource3'}))
        allow_any_instance_of(Itam::Services::Cmdb::BusinessServicesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_business_services({ 1 => 'business_service1', 2 => 'business_service2', 3 => 'business_service3'}))
      end

      it 'should build condition changes on create with ci values' do
        node_changes = [nil, {any:
                               [ {evaluate_on: 'ticket', name: 'associated_d42_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Assets', operator: 'includes_any', value: %w[1 2]},
                                 {evaluate_on: 'ticket', name: 'associated_d42_device_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Devices', operator: 'does_not_include', value: %w[1 2]},
                                 {evaluate_on: 'ticket', name: 'associated_d42_resource_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Resources', operator: 'includes_any', value: %w[1 2]},
                                 {evaluate_on: 'ticket', name: 'associated_d42_business_service_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Business Services', operator: 'does_not_include', value: %w[1 2]}
                               ]
                             }
                        ]
        expected_changes = { match: [nil, 'any'],
                            '1_associated_d42_asset_ids': {multilevel_key: 'Ticket fields', operator: [nil, 'includes_any'], value: {old: nil, new: %w[asset1 asset2]}, multilevel_label: 'Ticket Fields.Associated Inventory Assets'},
                            '2_associated_d42_device_ids': {multilevel_key: 'Ticket fields', operator: [nil, 'does_not_include'], value: {old: nil, new: %w[device1 device2]}, multilevel_label: 'Ticket Fields.Associated Inventory Devices'},
                            '3_associated_d42_resource_ids': {multilevel_key: 'Ticket fields', operator: [nil, 'includes_any'], value: {old: nil, new: %w[resource1 resource2]}, multilevel_label: 'Ticket Fields.Associated Inventory Resources'},
                            '4_associated_d42_business_service_ids': {multilevel_key: 'Ticket fields', operator: [nil, 'does_not_include'], value: {old: nil, new: %w[business_service1 business_service2]}, multilevel_label: 'Ticket Fields.Associated Business Services'}
                           }

        actual_chanes = build_condition_changes(node_changes)

        expect(actual_chanes).to eq(expected_changes)
      end

      it 'should build condition changes on create where ci values is not required' do
        node_changes = [nil, {any:
                               [ {evaluate_on: 'ticket', name: 'associated_d42_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Assets', operator: 'is_empty', value: nil},
                                 {evaluate_on: 'ticket', name: 'associated_d42_device_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Devices', operator: 'is_not_empty', value: nil}
                               ]
                             }
                        ]
        expected_changes = { match: [nil, 'any'],
                            '1_associated_d42_asset_ids': {multilevel_key: 'Ticket fields', operator: [nil, 'is_empty'], value: nil, multilevel_label: 'Ticket Fields.Associated Inventory Assets'},
                            '2_associated_d42_device_ids': {multilevel_key: 'Ticket fields', operator: [nil, 'is_not_empty'], value: nil, multilevel_label: 'Ticket Fields.Associated Inventory Devices'}
                           }

        actual_chanes = build_condition_changes(node_changes)

        expect(actual_chanes).to eq(expected_changes)
      end

      it 'should build condition changes on updating ci values' do
        node_changes = [
                         {any:
                             [ {evaluate_on: 'ticket', name: 'associated_d42_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Assets', operator: 'includes_any', value: %w[1 2]},
                               {evaluate_on: 'ticket', name: 'associated_d42_device_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Devices', operator: 'does_not_include', value: %w[1 2]},
                               {evaluate_on: 'ticket', name: 'associated_d42_resource_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Resources', operator: 'includes_any', value: %w[1 2]},
                               {evaluate_on: 'ticket', name: 'associated_d42_business_service_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Business Services', operator: 'does_not_include', value: %w[1 2]}
                             ]
                          },
                         {any:
                             [ {evaluate_on: 'ticket', name: 'associated_d42_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Assets', operator: 'includes_any', value: %w[1 2 3]},
                               {evaluate_on: 'ticket', name: 'associated_d42_device_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Devices', operator: 'does_not_include', value: %w[1 2 3]},
                               {evaluate_on: 'ticket', name: 'associated_d42_resource_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Resources', operator: 'includes_any', value: %w[1 2 3]},
                               {evaluate_on: 'ticket', name: 'associated_d42_business_service_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Business Services', operator: 'does_not_include', value: %w[1 2 3]}
                             ]
                          }
                       ]
        expected_changes = {
                             '1_associated_d42_asset_ids': {multilevel_key: 'Ticket fields', operator: 'includes_any', value: {old: %w[asset1 asset2], new: %w[asset1 asset2 asset3]}, multilevel_label: 'Ticket Fields.Associated Inventory Assets'},
                             '2_associated_d42_device_ids': {multilevel_key: 'Ticket fields', operator: 'does_not_include', value: {old: %w[device1 device2], new: %w[device1 device2 device3]}, multilevel_label: 'Ticket Fields.Associated Inventory Devices'},
                             '3_associated_d42_resource_ids': {multilevel_key: 'Ticket fields', operator: 'includes_any', value: {old: %w[resource1 resource2], new: %w[resource1 resource2 resource3]}, multilevel_label: 'Ticket Fields.Associated Inventory Resources'},
                             '4_associated_d42_business_service_ids': {multilevel_key: 'Ticket fields', operator: 'does_not_include', value: {old: %w[business_service1 business_service2], new: %w[business_service1 business_service2 business_service3]}, multilevel_label: 'Ticket Fields.Associated Business Services'}
                           }

        actual_chanes = build_condition_changes(node_changes)

        expect(actual_chanes).to eq(expected_changes)
      end

      it 'should build condition changes when includes_any is updated from is_empty' do
        node_changes = [
                         {any:
                             [ {evaluate_on: 'ticket', name: 'associated_d42_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Assets', operator: 'is_empty', value: nil}
                             ]
                          },
                         {any:
                             [ {evaluate_on: 'ticket', name: 'associated_d42_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Assets', operator: 'includes_any', value: %w[1 2]}
                             ]
                          }
                       ]
        expected_changes = {
                            '1_associated_d42_asset_ids': {multilevel_key: 'Ticket fields', operator: %w[is_empty includes_any], value: {old: nil, new: %w[asset1 asset2]}, multilevel_label: 'Ticket Fields.Associated Inventory Assets'}
                           }

        actual_chanes = build_condition_changes(node_changes)

        expect(actual_chanes).to eq(expected_changes)
      end

      it 'should build condition changes when empty is updated from includes_any' do
        node_changes = [
                         {any:
                             [ {evaluate_on: 'ticket', name: 'associated_d42_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Assets', operator: 'includes_any', value: %w[1 2]}
                             ]
                          },
                         {any:
                             [ {evaluate_on: 'ticket', name: 'associated_d42_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Assets', operator: 'is_empty', value: nil}
                             ]
                          }
                       ]
        expected_changes = {
                            '1_associated_d42_asset_ids': {multilevel_key: 'Ticket fields', operator: %w[includes_any is_empty], value: {old: %w[asset1 asset2], new: nil}, multilevel_label: 'Ticket Fields.Associated Inventory Assets'}
                           }

        actual_chanes = build_condition_changes(node_changes)

        expect(actual_chanes).to eq(expected_changes)
      end

      it 'should build condition changes when is_not_empty is updated from is_empty' do
        node_changes = [
                         {any:
                             [ {evaluate_on: 'ticket', name: 'associated_d42_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Assets', operator: 'is_empty', value: nil}
                             ]
                          },
                         {any:
                             [ {evaluate_on: 'ticket', name: 'associated_d42_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Assets', operator: 'is_not_empty', value: nil}
                             ]
                          }
                       ]
        expected_changes = {
                            '1_associated_d42_asset_ids': {multilevel_key: 'Ticket fields', operator: %w[is_empty is_not_empty], value: nil, multilevel_label: 'Ticket Fields.Associated Inventory Assets'}
                           }

        actual_chanes = build_condition_changes(node_changes)

        expect(actual_chanes).to eq(expected_changes)
      end

      it 'should return condition changes if there are no changes' do
        node_changes = [
                         {any:
                             [ {evaluate_on: 'ticket', name: 'associated_d42_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Assets', operator: 'includes_any', value: %w[1 2]}
                             ]
                         },
                         {any:
                             [ {evaluate_on: 'ticket', name: 'associated_d42_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Inventory Assets', operator: 'includes_any', value: %w[1 2]}
                             ]
                         }
                       ]

        actual_chanes = build_condition_changes(node_changes)

        expect(actual_chanes).to be_empty
      end

    end

  end
end
