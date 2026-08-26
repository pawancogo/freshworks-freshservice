# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Enrichment::ActivityServices::Helper, type: :helper do
  include TicketHelper
  include Ticket::TicketFieldsSpecHelper
  include Itil::ChangeHelper
  include Itil::BoLegoHelper
  include Cmdb::CmdbTestHelper
  include GroupHelper
  include WorkspaceHelper
  include Cmdb::ProductHelper

  setup :activate_authlogic

  before_all do
    @account.ticket_fields.custom_fields.destroy_all
  end

  before(:each) do
    @account.reload
    @account.make_current
    @account.clear_ticket_fields_from_cache
    @account.clear_change_fields_from_cache
    login_admin
    @agent.make_current
  end

  def account
    Account.current
  end

  context 'workflow' do
    it 'should parser system changes for webrequest node for ticket' do
      act_on = create_ticket
      node_name = Faker::Name.name
      actions_performed = [{name: :webrequest, value: {status: true, node_name: node_name}}]
      expected_result = {webrequest: {node_name: node_name, status: true}}
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to match(expected_result)
    end

    it 'should parser system changes for expression node for ticket' do
      act_on = create_ticket
      node_name = Faker::Name.name
      actions_performed = [{name: :expression, value: {status: true, node_name: node_name}}]
      expected_result = {expression: [{node_name: node_name, status: true}]}
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to match(expected_result)
    end

    it 'should audit system changes for ticket multi lookup via workflow automator' do
      act_on = create_ticket
      ms_tkt_field = create_multiselect_dropdown_field
      ticket_lookup_field = create_multi_lookup_field
      agent = @account.agents.sample
      actions_performed = [{name: "#{ms_tkt_field.prefered_ff_col}", value: ms_tkt_field.choices_hash.keys, field_type: ms_tkt_field.field_type, setter: 'update_to_ms'}, { name: "append___#{ticket_lookup_field.prefered_ff_col}", value: [agent.user_id.to_s], field_type: ticket_lookup_field.field_type, setter: 'add_to_ms'}]
      expected_result = {custom_fields: [ { name: ms_tkt_field.label, value: ms_tkt_field.choices_hash.values, field_type: 'custom_multi_select_dropdown'}, { name: ticket_lookup_field.label, operation_type: 'append', value: [agent.user.deactivated_name] }], delta_updates: []}
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to match(expected_result)
    end

    it 'should audit system changes for change lookup via workflow automator' do
      act_on = create_change
      ms_field = create_change_multiselect_dropdown_field
      multi_lookup_field = create_change_multi_lookup_field
      agent = @account.agents.sample
      actions_performed = [{name: "#{ms_field.column_name}", value: ms_field.choices_hash.keys, field_type: ms_field.field_type, setter: 'update_to_ms'}, { name: "append___#{multi_lookup_field.column_name}", value: [agent.user_id.to_s], field_type: multi_lookup_field.field_type, setter: 'add_to_ms'}]
      expected_result = {custom_fields: [ { name: ms_field.label, value: ms_field.choices_hash.values, field_type: 'custom_multi_select_dropdown'}, { name: multi_lookup_field.label, operation_type: 'append', value: [agent.user.deactivated_name] }], delta_updates: []}
      result = parse_system_changes({}, act_on, actions_performed)
      result[:custom_fields].each do |field|
        field[:value] = field[:value].sort
      end
      expect(result).to match(expected_result)
    end

    it 'should audit system changes for ticket single lookup via workflow automator' do
      act_on = create_ticket
      ticket_lookup_field = create_ticket_lookup_field
      agent = @account.agents.sample
      actions_performed = [{ name: ticket_lookup_field.prefered_ff_col, value: [agent.user_id.to_s], field_type: ticket_lookup_field.field_type, setter: 'update_to_lf'}]
      expected_result = { custom_fields: [ { name: ticket_lookup_field.label, value: [agent.user.deactivated_name], field_type: 'custom_lookup' }] }
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to match(expected_result)
    end

    it 'should audit system changes for Asset single lookup via workflow automator' do
      custom_field = create_ci_type_field({ci_type_id: "#{Cmdb::CiType.hardware.id}", col_type: 'dropdown', label: 'Agent Lookup', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_0_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": '1'}})
      act_on = create_config_item({ci_type_id: Cmdb::CiType.hardware.id, level_field_attributes: {"#{custom_field.name}": Cmdb::Location.last.id}})
      actions_performed = [{ name: custom_field.name, value: [Cmdb::Location.first.id.to_s], field_type: custom_field.field_type, setter: 'update_to_lf'}]
      expected_result = { type_fields: [ { name: custom_field.name, value: Cmdb::Location.first.name , field_type: 'custom_lookup', setter: 'update_to_lf' }] }
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to match(expected_result)
    end

    it 'should audit system changes for change custom object multi lookup when featre is enabled via workflow automator' do
      test_bo, dummy_entity = create_test_bo
      allow(Lego::LegoEntity).to receive(:find).and_return(dummy_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      act_on = create_change
      multi_lookup_field = create_change_multi_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id})
      actions_performed = [{ name: "append___#{multi_lookup_field.column_name}", value: ['1'], field_type: multi_lookup_field.field_type, setter: 'add_to_ms'}]
      expected_result = { delta_updates: [], custom_fields: [ { name: multi_lookup_field.label, operation_type: 'append', value: ['identity'] }] }
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to match(expected_result)
    ensure
      test_bo.destroy
    end

    it 'should parse system changes for date fields' do
      ticket_custom_date_field = create_custom_field_ticket('custom_date', :date)
      allow_any_instance_of(Account).to receive(:ticket_fields_from_cache).and_return([ticket_custom_date_field])
      act_on = create_ticket
      actions_performed = [
        { name: ticket_custom_date_field.name, value: '13 Apr, 2022' },
        { name: 'due_by', value: act_on.due_by }
      ]

      result = parse_system_changes({}, act_on, actions_performed)

      expect(result.dig(:due_by, :date_time).to_s).to eq(act_on.due_by.to_s)
    end

    it 'should return blank response for field not transformed (subject)' do
      act_on = create_ticket
      actions_performed = [
        { name: 'subject', value: 'Ticket subject' }
      ]
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to eq({})
    end

    it 'should parse system changes for planned attribute fields' do
      act_on = create_ticket(planned_start_date: Time.zone.now, planned_end_date: Time.zone.now + 7.days, planned_effort: 180)
      actions_performed = [
        { name: 'planned_start_date', value: act_on.planned_start_date },
        { name: 'planned_end_date', value: act_on.planned_end_date },
        { name: 'planned_effort', value: act_on.planned_effort }
      ]

      result = parse_system_changes({}, act_on, actions_performed)

      expect(result.dig(:planned_start_date).to_s).to eq(act_on.planned_start_date.to_s)
      expect(result.dig(:planned_end_date).to_s).to eq(act_on.planned_end_date.to_s)
      expect(result.dig(:planned_effort).to_s).to eq(act_on.planned_effort.to_s)
    end

    it 'should parse system changes for group id' do
      group = create_group(account)
      act_on = create_ticket({}, group)
      actions_performed = [
        { name: 'group_id', value: act_on.group.id }
      ]
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result.dig(:group, :id).to_s).to eq(act_on.group.id.to_s)
    end

    it 'should parse system changes for change approval status update' do
      act_on = create_change
      act_on.approval_status = 1
      act_on.save
      act_on.reload
      actions_performed = [{ name: 'approval_status', value: 1 }]
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result.dig(:approval_status).to_s).to eq("{id: 1, name: \"Approved\"}")
    end
  end

  context 'Asset System changes' do
    it 'should parse hyperlink field changes' do
      group = create_group(account)
      act_on = build_config_item({group_id: group.id})
      actions_performed = [
        { name: 'group_id', value: act_on.group_id }
      ]
      result = parse_system_changes({}, act_on, actions_performed).with_indifferent_access
      expect(result[:group_id][:id]).to eq(act_on.group_id)
    end

    it 'should parse hyperlink field as NONE' do
      act_on = build_config_item({group_id: nil})
      actions_performed = [
        { name: 'group_id', value: 98765 }
      ]
      result = parse_system_changes({}, act_on, actions_performed).with_indifferent_access
      expect(result[:group_id][:name]).to eq('none')
    end

    it 'should parse impact change' do
      act_on = build_config_item(impact: 1)
      actions_performed = [
        { name: 'impact', value: 1 }
      ]
      result = parse_system_changes({}, act_on, actions_performed).with_indifferent_access
      expect(result[:impact][:value]).to eq(act_on.impact)
      expect(result[:impact][:value_text]).to eq(act_on.impact_name.capitalize)
    end

    it 'should parse end of life change' do
      act_on = build_config_item(impact: 1)
      actions_performed = [
        { name: 'end_of_life', value: act_on.end_of_life.to_s }
      ]
      result = parse_system_changes({}, act_on, actions_performed).with_indifferent_access
      expect(result[:end_of_life][:value]).to eq(act_on.end_of_life.to_s)
    end

    it 'should parse type field change' do
      act_on = build_config_item
      hardware_id = Cmdb::CiType.hardware.id
      product = Itil::Product.create(name: 'test', ci_type_id: hardware_id)
      asset_state = Cmdb::CiTypeFieldValues.first
      actions_performed = [
        { name: "product_#{hardware_id}", value: "#{product.id}", field_type: 'custom_dropdown', setter: 'custom_field' },
        { name: "asset_state_#{hardware_id}", value: "#{asset_state.state_id}", field_type: 'custom_dropdown', setter: 'custom_field' },
        { name: "serial_number_#{hardware_id}", value: "1234", field_type: 'custom_dropdown', setter: 'custom_field' },
        { name: "last_audit_date_#{hardware_id}", value: 'Fri, 15 Dec 2023 00:00:00 IST +05:30', date_field: 'true', date_only: 'false', setter: 'custom_field' }
      ]
      expected_result = [
        { name: "product_#{hardware_id}", value: "#{product.id}", value_text: "#{product.name}", field_type: 'custom_dropdown', setter: 'custom_field' }.stringify_keys,
        { name: "asset_state_#{hardware_id}", value: "#{asset_state.state_id}", value_text: asset_state.name, field_type: 'custom_dropdown', setter: 'custom_field' }.stringify_keys,
        { name: "serial_number_#{hardware_id}", value: "1234", field_type: 'custom_dropdown', setter: 'custom_field' }.stringify_keys,
        { name: "last_audit_date_#{hardware_id}", value: 'Fri, 15 Dec 2023 00:00:00 IST +05:30', date_field: 'true', date_only: 'false', setter: 'custom_field', field_type: 'date' }.stringify_keys
      ]
      result = parse_system_changes({}, act_on, actions_performed).with_indifferent_access
      expect(result[:type_fields]).to eq(expected_result)
    end

    it 'should parse type field with duplicate default field name' do
      act_on = build_config_item
      hardware_id = Cmdb::CiType.hardware.id
      product = Itil::Product.create(name: 'test', ci_type_id: hardware_id)
      dup_product_field = create_ci_type_field(ci_type_id: Cmdb::CiType.computer.id, field_type: "custom_checkbox", col_type: "checkbox", column_name: "boolean_ci_01", label: "Product")
      actions_performed = [
        { name: "product_#{hardware_id}", value: "#{product.id}", field_type: 'custom_dropdown', setter: 'custom_field' },
        { name: dup_product_field.name, value: '1', field_type: 'custom_checkbox', setter: 'custom_field' }
      ]
      expected_result = [
        { name: "product_#{hardware_id}", value: "#{product.id}", value_text: "#{product.name}", field_type: 'custom_dropdown', setter: 'custom_field' }.stringify_keys,
        { name: dup_product_field.name, value: '1', field_type: 'custom_checkbox', setter: 'custom_field' }.stringify_keys
      ]
      result = parse_system_changes({}, act_on, actions_performed).with_indifferent_access
      expect(result[:type_fields]).to eq(expected_result)
    end

    it 'should parse type field change with value none when product nullify action is selected and vendor deleted' do
      act_on = build_config_item
      hardware_id = Cmdb::CiType.hardware.id
      vendor = Itil::Vendor.last
      asset_state = Cmdb::CiTypeFieldValues.last
      actions_performed = [
        { name: "product_#{hardware_id}", value: '', field_type: 'custom_dropdown', setter: 'custom_field' },
        { name: "vendor_#{hardware_id}", value: "#{vendor.id + 100}", field_type: 'custom_dropdown', setter: 'custom_field' },
        { name: "asset_state_#{hardware_id}", value: "#{asset_state.id + 100}" , field_type: 'custom_dropdown', setter: 'custom_field' }

      ]
      expected_result = [
        { name: "product_#{hardware_id}", value: 'none', value_text: 'none', field_type: 'custom_dropdown', setter: 'custom_field' }.stringify_keys,
        { name: "vendor_#{hardware_id}", value: "#{vendor.id + 100}", value_text: nil, field_type: 'custom_dropdown', setter: 'custom_field' }.stringify_keys,
        { name: "asset_state_#{hardware_id}", value: "#{asset_state.id + 100}", value_text: nil, field_type: 'custom_dropdown', setter: 'custom_field' }.stringify_keys

      ]
      result = parse_system_changes({}, act_on, actions_performed).with_indifferent_access
      expect(result[:type_fields]).to eq(expected_result)
    end

    it 'should parse system changes for webrequest node for asset' do
      act_on = build_config_item
      node_name = Faker::Name.name
      actions_performed = [{name: :webrequest, value: {status: true, node_name: node_name}}]
      expected_result = {webrequest: {node_name: node_name, status: true}}
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to match(expected_result)
    end

    it 'should parse system changes for timer node for asset' do
      act_on = build_config_item
      node_name = Faker::Name.name
      actions_performed = [{name: :timer, value: {status: true, node_name: node_name, reason: 'test'}}]
      expected_result = {timer: {node_name: node_name, status: true, reason: 'test'}}
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to match(expected_result)
    end

    it 'should parse system changes for orchestration node for asset' do
      act_on = build_config_item
      node_name = Faker::Name.name
      actions_performed = [{name: :orchestration, value: {status: true, app_name: node_name, app_action: 'test'}}]
      expected_result = {orchestration: {app_name: node_name, status: true, app_action: 'test'}}
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to match(expected_result)
    end

    it 'should parse system changes for expression node for asset' do
      act_on = build_config_item
      node_name = Faker::Name.name
      actions_performed = [{name: :expression, value: {status: true, node_name: node_name}}]
      expected_result = {expression: [{node_name: node_name, status: true}]}
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to match(expected_result)
    end

    it 'should skip parsing email changes' do
      act_on = build_config_item
      actions_performed = [ {name: 'send_email_to', value: { }} ]
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to match({})
    end
  end

  context 'ESM Enabled Workflow' do
    it 'should parse system changes for group id' do
      group = create_group(account)
      act_on = create_ticket({}, group)
      actions_performed = [
        { name: 'group_id', value: act_on.group.id }
      ]
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result.dig(:group, :id).to_s).to eq(act_on.group.id.to_s)
      expect(result.dig(:group, :workspace_id)).to eq(act_on.group.workspace_id)
    end

    it 'should parse system changes for department_id with nil' do
      act_on = create_ticket
      actions_performed = [{name: :department_id, value: nil }]
      expected_result = {department: {id: 0, name: Enrichment::Constant::NONE }}
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to match(expected_result)
    end

    it 'should parse system changes for department_id with value' do
      department = create_department
      act_on = create_ticket(department_id: department.id)
      actions_performed = [{name: :department_id, value: department.id }]
      expected_result = {department: {id: department.id, name: department.name}}
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result).to match(expected_result)
    end

    it 'should parse system changes from alert automator' do
      note = Faker::Lorem.word
      tag = Faker::Lorem.word
      department = create_department
      act_on = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts],
          category: "Hardware", department_id: department.id)

      allow(Ams::AlertWorkflowUtil).to receive(:alert_automator_only_account?).and_return(true)
      actions_performed = [
        { name: 'category', value: act_on.category },
        { name: 'add_note', value: note },
        { name: 'add_tag', value: tag },
        { name: 'department', value: department.id }
      ]
      result = parse_system_changes({}, act_on, actions_performed, Va::Config::ALERT_WORKFLOW)
      expect(result.dig(:category_name).to_s).to eq(act_on.category)
      expect(result.dig(:add_note).size).to eq(1)
      expect(result.dig(:add_tag).first.to_s).to eq(tag)
      expect(result.dig(:department, :id).to_s).to eq(act_on.department.id.to_s)
      expect(result.dig(:department, :name).to_s).to eq(act_on.department.name)
    end

    it 'should not parse system changes without Va::Config::ALERT_WORKFLOW in args' do
      note = Faker::Lorem.word
      tag = Faker::Lorem.word
      department = create_department
      act_on = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts],
          category: "Hardware", department_id: department.id)

      allow(Ams::AlertWorkflowUtil).to receive(:alert_automator_only_account?).and_return(true)
      actions_performed = [
        { name: 'category', value: act_on.category },
        { name: 'add_note', value: note },
        { name: 'add_tag', value: tag },
        { name: 'department', value: department.id }
      ]
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result.size).to eq(0)
    end

    it 'should not parse invalid system changes from alert automator' do
      act_on = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])

      allow(Ams::AlertWorkflowUtil).to receive(:alert_automator_only_account?).and_return(true)
      actions_performed = [{ name: 'invalid' }]
      result = parse_system_changes({}, act_on, actions_performed)
      expect(result.size).to eq(0)
    end
  end
end
