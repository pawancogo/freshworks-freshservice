# frozen_string_literal: false
require 'spec_helper'

describe Itil::WorkflowReaderCentralMethods, type: :unit do
  setup :activate_authlogic
  include TicketHelper
  include Itil::WorkflowReaderCentralMethods
  include Itil::WorkflowNodeCentralMethods
  include TaskHelper
  include WorkflowsHelper
  include WorkspaceHelper
  include GroupHelper
  include Catalog::ItemHelper
  include Itil::ItilModuleHelper
  include Cmdb::CmdbTestHelper
  include Itil::BoLegoHelper
  include Ticket::TicketFieldsTestHelper
  include ItamSpecHelper

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
    @test_bo, @dummy_entity = spec_create_bo_with_all_field_types({'field_list': %w[item_name agent_group bo_display_id number all_users agents departments service_items groups locations cabs impact order_by bo_display_id end_of_life bo_invalid_field bo_invalid_source] })
    allow_any_instance_of(Itil::BusinessObject).to receive(:lego_entity).and_return(@dummy_entity)
    allow_any_instance_of(Account).to receive(:er_wf_reader_audit_log?).and_return(true)

    # Itil::Department cannot be saved in this setup (formserv callbacks need department_form); fake id/name
    # and patch name resolution so reader audit specs still assert human-readable department labels.
    dep = department
    allow(self).to receive(:fetch_field_name_for_ids).and_wrap_original do |orig, source_ids, target_ids, table_name, default_hash = {}|
      next orig.call(source_ids, target_ids, table_name, default_hash) unless table_name.to_s == 'departments'

      old_n, new_n = orig.call(source_ids, target_ids, table_name, default_hash)
      did = dep.id.to_s
      old_n = dep.name if source_ids.present? && source_ids.to_s == did && old_n.blank?
      new_n = dep.name if target_ids.present? && target_ids.to_s == did && new_n.blank?
      [old_n, new_n]
    end
  end

  let(:category) { create_service_category }
  let(:group) { create_group(account, {name: 'Service Design Team'}) }
  let(:group_two) { create_group(account, {name: 'Design Team'}) }
  let(:users) { add_new_user(account, {name: 'support'}) }
  let(:sr_item) { create_service_item(category.id, {name: 'Adobe Illustrator CC'}) }
  let(:sr_item_two) { create_service_item(category.id, {name: 'Figma'}) }
  let(:department) { Struct.new(:id, :name).new(rand(900_000_000..2_000_000_000), "Software Team #{SecureRandom.hex(4)}") }
  let(:location) { create_location({name: 'India'}) }
  let(:cab) { create_cab(account, 'Change Planning test', 'test') }
  let(:cmdb_ci_type) { create_ci_type }

  def account
    Account.current
  end

  def workspace
    Workspace.current
  end

  context 'creating a reader node' do
    context  'reading a custom object' do

      it 'do not build reader changes if the flag is not enabled' do
        allow_any_instance_of(Account).to receive(:er_wf_reader_audit_log?).and_return(false)
        node_changes = [nil, {all: [{name: "item_name", operator: "is", value: sr_item.id.to_s, field_type: "custom_dropdown", lookup_type: "requested_catalog_items"},
                                     {name: "agent_group", operator: "is", value: group.id.to_s, lookup_type: "group_id"}
        ],
                              evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "5"}]
        result = build_reader_changes(node_changes)
        expect(result).to eq({})
      end

      it 'detects return_type when prior reader data used string keys (central / DB shape)' do
        old_reader = {
          'all' => [],
          'evaluate_on' => @test_bo.id.to_i,
          'evaluate_type' => 'custom_objects',
          'order_by' => 'DESC',
          'sort_by' => 'bo_updated_at',
          'return_type' => 1
        }
        new_reader = old_reader.deep_dup
        new_reader['return_type'] = 2
        result = build_reader_changes([old_reader, new_reader])
        expect(result[:return_type]).to eq([1, 2])
      end

      it 'does not emit return_type when values only differ by string vs integer encoding' do
        old_reader = {
          'all' => [],
          'evaluate_on' => @test_bo.id.to_i,
          'evaluate_type' => 'custom_objects',
          'order_by' => 'DESC',
          'sort_by' => 'bo_updated_at',
          'return_type' => '1'
        }
        new_reader = old_reader.except('return_type').symbolize_keys
        new_reader[:all] = []
        new_reader[:return_type] = 1
        result = build_reader_changes([old_reader, new_reader])
        expect(result).not_to have_key(:return_type)
      end

      it 'detects last filter row replacement when data.all rows use string keys (Hypertrail / snapshot shape)' do
        meta = {
          'evaluate_on' => @test_bo.id.to_i,
          'evaluate_type' => 'custom_objects',
          'order_by' => 'DESC',
          'sort_by' => 'bo_updated_at',
          'label_id' => '3',
          'return_type' => 1
        }
        old_reader = meta.merge(
          'all' => [
            { 'name' => 'bo_display_id', 'operator' => 'is', 'value' => '1' },
            { 'name' => 'number', 'operator' => 'is', 'value' => '7' },
            { 'name' => 'agents', 'operator' => 'is', 'value' => users.id.to_s, 'lookup_type' => 'owner_id' },
            { 'name' => 'number', 'operator' => 'is', 'value' => '99' }
          ]
        )
        new_reader = meta.merge(
          'all' => [
            { 'name' => 'bo_display_id', 'operator' => 'is', 'value' => '1' },
            { 'name' => 'number', 'operator' => 'is', 'value' => '7' },
            { 'name' => 'agents', 'operator' => 'is', 'value' => users.id.to_s, 'lookup_type' => 'owner_id' },
            { 'name' => 'bo_display_id', 'operator' => 'is', 'value' => '1 Apr, 2026' }
          ]
        )
        result = build_reader_changes([old_reader, new_reader])
        expect(result).to include(
          '4_number': hash_including(
            field_name: 'number',
            operator: ['is', nil],
            value: { old: '99', new: nil }
          ),
          '5_bo_display_id': hash_including(
            field_name: 'bo_display_id',
            operator: [nil, 'is'],
            value: { old: nil, new: '1 Apr, 2026' }
          )
        )
        expect(result.keys.grep(/^[0-9]+_/).size).to eq(2)
      end

      it 'falls back to generic reader diff when CO dropdown resolution returns no diff (TPCR / lookup fields)' do
        allow(self).to receive(:resolve_dropdown_field).and_return([true, {}])
        meta = {
          evaluate_on: @test_bo.id.to_i,
          evaluate_type: 'custom_objects',
          order_by: 'DESC',
          sort_by: 'bo_updated_at',
          label_id: '1',
          return_type: 2
        }
        old_reader = meta.merge(
          all: [
            { name: 'bo_display_id', operator: 'is', value: '1' },
            { name: 'number', operator: 'is', value: '2' },
            { name: 'agents', operator: 'is', value: users.id.to_s, lookup_type: 'owner_id' }
          ]
        )
        new_reader = meta.merge(
          all: old_reader[:all] + [
            { name: 'priority', operator: 'is', parent_value: 'ticket_fields', value: 'auto_name_1620004018' }
          ]
        )
        result = build_reader_changes([old_reader, new_reader])
        expect(result).to have_key(:'4_priority')
        expect(result[:'4_priority']).to match(
          hash_including(:operator, :value, field_name: 'priority', parent_value: { old: nil, new: 'ticket_fields' })
        )
      end

      it 'includes parent_value when it is unchanged so activity log can resolve ticket/SR field tokens' do
        expect(self).not_to receive(:resolve_dropdown_field)
        meta = {
          evaluate_on: @test_bo.id.to_i,
          evaluate_type: 'custom_objects',
          order_by: 'DESC',
          sort_by: 'bo_updated_at',
          label_id: '1',
          return_type: 2
        }
        old_reader = meta.merge(
          all: [
            { name: 'priority', operator: 'is', parent_value: 'ticket_fields', value: 'major_incident_type_1776409023' }
          ]
        )
        new_reader = meta.merge(
          all: [
            { name: 'priority', operator: 'is', parent_value: 'ticket_fields', value: 'type' }
          ]
        )
        result = build_reader_changes([old_reader, new_reader])
        expect(result[:'1_priority'][:parent_value]).to eq('ticket_fields')
        expect(result[:'1_priority'][:value]).to eq({ old: 'major_incident_type_1776409023', new: 'type' })
      end

      it 'falls back when CO dropdown resolves to identical labels but raw priority / parent differ (lookup vs direct)' do
        allow(self).to receive(:resolve_dropdown_field).and_return(
          [true, { operator: %w[is is], value: { old: 'Low', new: 'Low' } }]
        )
        meta = {
          evaluate_on: @test_bo.id.to_i,
          evaluate_type: 'custom_objects',
          order_by: 'DESC',
          sort_by: 'bo_updated_at',
          label_id: '1',
          return_type: 2
        }
        old_reader = meta.merge(
          all: [
            { name: 'room_no', operator: 'is', value: '1' },
            { name: 'approver', operator: 'is', parent_value: 'service_request_fields', value: 'requested_catalog_items' },
            { name: 'priority', operator: 'is', value: '1' }
          ]
        )
        new_reader = meta.merge(
          all: [
            { name: 'room_no', operator: 'is', value: '1' },
            { name: 'approver', operator: 'is', parent_value: 'service_request_fields', value: 'requested_catalog_items' },
            { name: 'priority', operator: 'is', parent_value: 'ticket_fields', value: 'major_incident_type_1776409023' }
          ]
        )
        result = build_reader_changes([old_reader, new_reader])
        expect(result[:'3_priority'][:value]).to eq({ old: '1', new: 'major_incident_type_1776409023' })
        expect(result[:'3_priority'][:parent_value]).to eq({ old: nil, new: 'ticket_fields' })
      end

      it 'builds reader changes when switching evaluate_type from custom_objects to assets (no blended type)' do
        old_reader = {
          all: [],
          evaluate_on: @test_bo.id.to_i,
          evaluate_type: 'custom_objects',
          order_by: 'DESC',
          sort_by: 'bo_updated_at'
        }
        new_reader = {
          all: [],
          evaluate_on: 'asset_fields',
          evaluate_type: 'assets',
          order_by: 'DESC',
          sort_by: 'updated_at'
        }
        expect { build_reader_changes([old_reader, new_reader]) }.not_to raise_error
        result = build_reader_changes([old_reader, new_reader])
        expect(result[:evaluate_on]).to eq([@test_bo.id.to_i, 'asset_fields'])
        expect(result[:evaluate_type]).to eq(%w[custom_objects assets])
        expect(result[:sort_by]).to eq(%w[bo_updated_at updated_at])
      end

      it 'when evaluate_type changes with non-empty all on both sides, merges removal and addition diffs' do
        old_reader = {
          all: [{ name: 'priority', operator: 'is', value: '1' }],
          evaluate_on: 1,
          evaluate_type: 'ticket',
          order_by: 'DESC',
          sort_by: 'created_at'
        }
        new_reader = {
          all: [{ name: 'priority', operator: 'is', value: '2' }],
          evaluate_on: 1,
          evaluate_type: 'problem',
          order_by: 'DESC',
          sort_by: 'created_at'
        }
        result = build_reader_changes([old_reader, new_reader])
        expect(result.keys.map(&:to_s)).to include(match(/priority/))
      end

      it 'build reader changes with a new service approval request object' do
        node_changes = [nil, {all: [{name: "item_name", operator: "is", value: sr_item.id.to_s, field_type: "custom_dropdown", lookup_type: "requested_catalog_items"},
                                     # {:name=>"category", :operator=>"is", :field_type=>"default_category", :value=>"1", :rule_type=>"nested_rule", :nested_rules=>[{:name=>"sub_category", :value=>"2", :column_name=>"sub_category"}, {:name=>"item_category", :value=>"3", :column_name=>"item_category"}], :nested_label=>"Hardware"},
                                     {name: "agent_group", operator: "is", value: group.id.to_s, lookup_type: "group_id"}
        ],
                              evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "5"}]
        result = build_reader_changes(node_changes)
        compare = {"1_item_name": {operator: [nil, "is"], value: {old: nil, new: sr_item.name}, field_name: "item_name"},
                   #                    # :"3_category"=>{:operator=>[nil, "is"], :value=>{:old=>nil, :new=>["Hardware", nil, nil]}, :field_name=>"category"},
                   "2_agent_group": {operator: [nil, "is"], value: {old: nil, new: group.name}, field_name: "agent_group"},
                   evaluate_on: [nil, @test_bo.id.to_i], order_by: [nil, "DESC"], sort_by: [nil, "bo_updated_at"], evaluate_type: [nil, "custom_objects"], label_id: [nil, "5"]}
        expect(result).to eq(compare)
      end

      it 'build reader changes with a new custom object having number field' do
        node_changes = [nil, {all: [{name: "bo_display_id", operator: "is", value: "1"},
                                     {name: "number", operator: "is", value: "{{ticket.id}}"}],
                              evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "6"}]
        result = build_reader_changes(node_changes)
        compare = {"1_bo_display_id": {operator: [nil, "is"], value: {old: nil, new: "1"}, field_name: "bo_display_id"},
                   "2_number": {operator: [nil, "is"], value: {old: nil, new: "{{ticket.id}}"}, field_name: "number"},
                   evaluate_on: [nil, @test_bo.id.to_i], order_by: [nil, "DESC"], sort_by: [nil, "bo_updated_at"], evaluate_type: [nil, "custom_objects"], label_id: [nil, "6"]}
        expect(result).to eq(compare)
      end

      it 'build reader changes with a new custom object having lookup fields' do
        node_changes = [nil, {all: [{name: "all_users", operator: "is", value: users.id.to_s, lookup_type: "requester_id"},
                                     {name: "agents", operator: "is", value: users.id.to_s, lookup_type: "owner_id"},
                                     {name: "departments", operator: "is", value: department.id.to_s, lookup_type: "department_id"},
                                     {name: "service_items", operator: "is", value: sr_item.id.to_s, field_type: "custom_dropdown", lookup_type: "requested_catalog_items"},
                                     {name: "groups", operator: "is", value: group.id.to_s, lookup_type: "group_id"},
                                     {name: "locations", operator: "is", value: location.id.to_s, lookup_type: "locations"},
                                     {name: "cabs", operator: "is", value: cab.id.to_s, lookup_type: "cabs"}
        ],
                              evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "7"}]
        result = build_reader_changes(node_changes)
        compare = {"1_all_users": {operator: [nil, "is"], value: {old: nil, new: users.name}, field_name: "all_users"},
                   "2_agents": {operator: [nil, "is"], value: {old: nil, new: users.name}, field_name: "agents"},
                   "3_departments": {operator: [nil, "is"], value: {old: nil, new: department.name}, field_name: "departments"},
                   "4_service_items": {operator: [nil, "is"], value: {old: nil, new: sr_item.name}, field_name: "service_items"},
                   "5_groups": {operator: [nil, "is"], value: {old: nil, new: group.name}, field_name: "groups"},
                   "6_locations": {operator: [nil, "is"], value: {old: nil, new: location.name}, field_name: "locations"},
                   "7_cabs": {operator: [nil, "is"], value: {old: nil, new: cab.name}, field_name: "cabs"},
                   evaluate_on: [nil, @test_bo.id.to_i], order_by: [nil, "DESC"], sort_by: [nil, "bo_updated_at"], evaluate_type: [nil, "custom_objects"], label_id: [nil, "7"]}
        expect(result).to eq(compare)
      end

      it 'build reader changes with a new custom object having tcpr dropdown fields with ticket_type' do
        dropdown_field_name, value, value_id = create_dropdown_field_data(@dummy_entity, 'bo_dropdown_priority', %w[Low Medium])
        dropdown_ticket_type_field_name, ticket_type_value, ticket_type_value_id = create_dropdown_field_data(@dummy_entity, 'bo_dropdown_ticket_type', ['Incident', 'Service Request', 'Major Incident'])

        node_changes = [nil, {all: [{name: dropdown_field_name, operator: "is", value: value_id},
                                     {name: dropdown_ticket_type_field_name, operator: "is", value: ticket_type_value_id}],
                              evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "17"}]
        result = build_reader_changes(node_changes)
        compare = {"1_#{dropdown_field_name}": {operator: [nil, "is"], value: {old: nil, new: value}, field_name: dropdown_field_name},
                  "2_#{dropdown_ticket_type_field_name}": {operator: [nil, "is"], value: {old: nil, new: ticket_type_value}, field_name: dropdown_ticket_type_field_name},
                  evaluate_on: [nil, @test_bo.id.to_i], evaluate_type: [nil, "custom_objects"], order_by: [nil, "DESC"], sort_by: [nil, "bo_updated_at"], label_id: [nil, "17"]}
        expect(result).to eq(compare)
      end
      it 'build reader changes with service item and requester as dropdown ' do
        field_name, choices, choices_ids = extract_service_item_field_data(@dummy_entity, 'bo_dropdown_service_request_drop_down')
        requester_field_name, requester_choice_value, requester_choice_id = extract_requester_data(@dummy_entity, 'bo_dropdown_requester_language')
        node_changes = [nil, {all: [{name: field_name, operator: "is", value: choices_ids[0]},
                                     {name: requester_field_name, operator: "is", value: requester_choice_id}],
                              evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "17"}]
        result = build_reader_changes(node_changes)
        compare = {"1_#{field_name}": {operator: [nil, "is"], value: {old: nil, new: choices[0]}, field_name: field_name},
                   "2_#{requester_field_name}": {operator: [nil, "is"], value: {old: nil, new: requester_choice_value}, field_name: requester_field_name},
                   evaluate_on: [nil, @test_bo.id.to_i], evaluate_type: [nil, "custom_objects"], order_by: [nil, "DESC"], sort_by: [nil, "bo_updated_at"], label_id: [nil, "17"]}
        expect(result).to eq(compare)

      end

      it 'resolve_dropdown_field uses resolve_dropdown_values for CO auto_complete fields (nested lookup sources)' do
        lf = lego_field_with_sr_drop(:auto_complete)
        allow(@test_bo).to receive(:lego_fields).and_return([lf])
        @business_object = @test_bo
        seq = 0
        allow(self).to receive(:resolve_dropdown_values) do
          seq += 1
          { operator: 'is', value: seq.to_s }
        end
        is_dropdown, = send(:resolve_dropdown_field,
          { name: lf.name, operator: 'is', value: '1' },
          { name: lf.name, operator: 'is', value: '2' })
        expect(is_dropdown).to be true
        expect(seq).to eq(2)
      end

      it 'build reader changes with custom and category dependent fields' do
        field_name, choices, choices_ids = extract_dependent_dd_field_data(@dummy_entity, 'bo_dependent_dd_one')
        cat_field_name, cat_choices, cat_choices_ids = extract_dependent_dd_field_data(@dummy_entity, 'bo_dropdown_category_dependent')
        node_changes = [nil, {all: [{name: field_name, operator: "is", field_type: "nested_field", value: choices_ids[0], rule_type: "nested_rule",
                                      nested_rules: [{name: "dependent_level_two", value: choices_ids[1]}, {name: "dependent_level_3", value: choices_ids[2]}], nested_label: "test1"},
                                     {name: cat_field_name, operator: "is", field_type: "nested_field", value: cat_choices_ids[0], rule_type: "nested_rule",
                                      nested_rules: [{name: "dependent_level_two", value: cat_choices_ids[1]}, {name: "dependent_level_3", value: cat_choices_ids[2]}], nested_label: "test2"}],
                              evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "17"}]
        result = build_reader_changes(node_changes)
        entry1 = result[:"1_#{field_name}"]
        expect(entry1).to include(operator: [nil, "is"], value: {old: nil, new: choices}, field_name: field_name)
        expect(entry1).to include(:field_type, :nested_label, :nested_rules, :rule_type)
        entry2 = result[:"2_#{cat_field_name}"]
        expect(entry2).to include(operator: [nil, "is"], value: {old: nil, new: cat_choices}, field_name: cat_field_name)
        expect(entry2).to include(:field_type, :nested_label, :nested_rules, :rule_type)
        expect(result).to include(evaluate_on: [nil, @test_bo.id.to_i], evaluate_type: [nil, "custom_objects"],
                                  order_by: [nil, "DESC"], sort_by: [nil, "bo_updated_at"], label_id: [nil, "17"])
      end
      it 'build reader changes with custom identifier dependent fields' do
        lego_records = create_lego_records(@test_bo)
        lego_stub_records = LegoEntityFaker.lego_entity_records(@test_bo.lego_entity_id, lego_records)
        allow(Account.current.business_objects).to receive(:find_by).and_return(@test_bo)
        allow(Lego::LegoEntity).to receive(:find).and_return(@dummy_entity)
        allow(Lego::LegoRecord).to receive(:where).and_return(lego_stub_records)
        node_changes = [nil, {all: [{name: "bo_custom_identifier", operator: "is", value: "90_9", lookup_type: "custom_objects"}],
               evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "9"}]
        result = build_reader_changes(node_changes)
        compare = {"1_bo_custom_identifier": {operator: [nil, "is"], value: {old: nil, new: "dummy"}, field_name: "bo_custom_identifier"},
                   evaluate_on: [nil, @test_bo.id.to_i], evaluate_type: [nil, "custom_objects"], order_by: [nil, "DESC"], sort_by: [nil, "bo_updated_at"], label_id: [nil, "9"]}
        expect(result).to eq(compare)
      end
      it 'build reader changes with parent_value field' do
        node_changes = [nil, {all: [{name: "item_name", operator: "is", parent_value: "service_request_fields", value: "requested_catalog_items"}],
                              evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "12"}]
        result = build_reader_changes(node_changes)
        compare = {"1_item_name": {operator: [nil, "is"], value: {old: nil, new: "requested_catalog_items"}, parent_value: {old: nil, new: "service_request_fields"}, field_name: "item_name"},
                   evaluate_on: [nil, @test_bo.id.to_i], evaluate_type: [nil, "custom_objects"], order_by: [nil, "DESC"], sort_by: [nil, "bo_updated_at"], label_id: [nil, "12"]}
        expect(result).to eq(compare)
      end
      it 'build reader changes with reader parent' do
        node_changes = [nil, {all: [{name: "bo_display_id", operator: "is", parent_value: "R1 - Read from simple_object", value: "bo_display_id", parent_node_id: 60001, parent_type: "reader"}],
                              evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "2"}]
        result = build_reader_changes(node_changes)
        compare = {"1_reader": {operator: [nil, "is"], value: {old: nil, new: "bo_display_id"}, parent_value: {old: nil, new: "R1 - Read from simple_object"}, field_name: "bo_display_id"},
                   evaluate_on: [nil, @test_bo.id.to_i], evaluate_type: [nil, "custom_objects"], order_by: [nil, "DESC"], sort_by: [nil, "bo_updated_at"], label_id: [nil, "2"]}
        expect(result).to eq(compare)
      end
      it 'build reader changes with invalid field type' do
        node_changes = [nil, {all: [{name: "bo_invalid_field", operator: "is", value: "invalid_value"}],
                              evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "2"}]
        result = build_reader_changes(node_changes) # no resolution will happen, will return the value as such
        compare = {"1_bo_invalid_field": {operator: [nil, "is"], value: {old: nil, new: "invalid_value"}, field_name: "bo_invalid_field"},
                   evaluate_on: [nil, @test_bo.id.to_i], evaluate_type: [nil, "custom_objects"], order_by: [nil, "DESC"], sort_by: [nil, "bo_updated_at"], label_id: [nil, "2"]}
        expect(result).to eq(compare)
      end
      it 'build reader changes with invalid source id' do
        node_changes = [nil, {all: [{name: "bo_invalid_source", operator: "is", value: "invalid_value"}],
                              evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "2"}]
        result = build_reader_changes(node_changes) # no resolution will happen, will return the value as such
        compare = {"1_bo_invalid_source": {operator: [nil, "is"], value: {old: nil, new: "invalid_value"}, field_name: "bo_invalid_source"},
                   evaluate_on: [nil, @test_bo.id.to_i], evaluate_type: [nil, "custom_objects"], order_by: [nil, "DESC"], sort_by: [nil, "bo_updated_at"], label_id: [nil, "2"]}
        expect(result).to eq(compare)
      end
      it 'build reader changes with custom identifier dependent values and not dropdown values' do
        lego_stub_records = LegoEntityFaker.lego_entity_records(@test_bo.lego_entity_id, [])
        allow(Account.current.business_objects).to receive(:find_by).and_return(@test_bo)
        allow(Lego::LegoEntity).to receive(:find).and_return(@dummy_entity)
        allow(Lego::LegoRecord).to receive(:where).and_return(lego_stub_records)
        node_changes = [nil, {all: [{name: "bo_custom_identifier", operator: "is", parent_value: "ticket_fields", value: "group_id"}],
                              evaluate_on: @test_bo.id.to_s, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "4"}]
        result = build_reader_changes(node_changes)
        compare = {"1_bo_custom_identifier": {operator: [nil, "is"], value: {old: nil, new: "group_id"}, parent_value: {old: nil, new: "ticket_fields"}, field_name: "bo_custom_identifier"},
         evaluate_on: [nil, @test_bo.id.to_s], evaluate_type: [nil, "custom_objects"], order_by: [nil, "DESC"], sort_by: [nil, "bo_updated_at"], label_id: [nil, "4"]}
        expect(result).to eq(compare)
      end
    end

    context  'reading an asset object' do
      it 'build reader changes with a new asset object' do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
        impact_map = Cmdb::CmdbHelper::BUSINESS_IMPACT_ID_VALUE.map { |item| [item[:id], item[:value]] }.to_h
        impact_id, impact_value = impact_map.first
        node_changes = [nil, {all: [{name: "display_id", operator: "is", value: "1"},
                                     {name: "name", operator: "is", parent_value: "ticket_fields", value: "description"},
                                     {name: "ci_type_id", operator: "is", value: cmdb_ci_type.id.to_s},
                                     {name: "impact", operator: "is", value: impact_id.to_s},
                                     {name: "location_id", operator: "is", value: location.id.to_s, lookup_type: "locations"},
                                     {name: "agent_id", operator: "is", value: users.id.to_s, lookup_type: "owner_id"},
                                     {name: "user_id", operator: "is", value: users.id.to_s, lookup_type: "requester_id"},
                                     {name: "group_id", operator: "is", value: group.id.to_s, lookup_type: "group_id"},
                                     {name: "end_of_life", operator: "not_atleast_away", value: "100"}],
                              evaluate_on: "asset_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "assets", label_id: "8"}]
        result = build_reader_changes(node_changes)
        compare = {"1_display_id": {operator: [nil, "is"], value: {old: nil, new: "1"}, field_name: "display_id"},
                   "2_name": {operator: [nil, "is"], value: {old: nil, new: "description"}, parent_value: {old: nil, new: "ticket_fields"}, field_name: "name"},
                   "3_ci_type_id": {operator: [nil, "is"], value: {old: nil, new: cmdb_ci_type.label}, field_name: "ci_type_id"},
                   "4_impact": {operator: [nil, "is"], value: {old: nil, new: impact_value}, field_name: "impact"},
                   "5_location_id": {operator: [nil, "is"], value: {old: nil, new: location.name}, field_name: "location_id"},
                   "6_agent_id": {operator: [nil, "is"], value: {old: nil, new: users.name}, field_name: "agent_id"},
                   "7_user_id": {operator: [nil, "is"], value: {old: nil, new: users.name}, field_name: "user_id"},
                   "8_group_id": {operator: [nil, "is"], value: {old: nil, new: group.name}, field_name: "group_id"},
                   "9_end_of_life": {operator: [nil, "not_atleast_away"], value: {old: nil, new: "100"}, field_name: "End of Life"},
                   evaluate_on: [nil, "asset_fields"], order_by: [nil, "DESC"], sort_by: [nil, "updated_at"], evaluate_type: [nil, "assets"], label_id: [nil, "8"]}
        expect(result).to eq(compare)
      end
    end

    context 'reader changes for advanced itam entities' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      end

      it 'build reader changes with a new inventory asset object' do
        test_asset_type = { 1 => 'asset_type1'}
        node_changes = [nil, {all: [{name: 'id', operator: 'is', value: "1"},
                                     {name: 'name', operator: 'is', parent_value: "ticket_fields", value: "name"},
                                     {name: 'asset_type_id', operator: 'is', value: test_asset_type.key('asset_type1').to_s, lookup_type: 'asset_types'},
                                     {name: 'impact', operator: 'is', value: Itam::Constants::IMPACT_FIELD_CHOICES[0]['id']},
                                     {name: 'agent_id', operator: 'is', value: users.id.to_s, lookup_type: "owner_id"},
                                     {name: 'user_id', operator: 'is', value: users.id.to_s, lookup_type: "requester_id"},
                                     {name: 'group_id', operator: 'is', value: group.id.to_s, lookup_type: "group_id"},
                                     {name: 'department_id', operator: 'is', value: department.id.to_s, lookup_type: "department_id"}],
                              evaluate_on: "inventory_asset_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "inventory_assets", label_id: "1"}]
        allow_any_instance_of(Itam::Services::Cmdb::AssetTypesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_asset_types(test_asset_type))
        expected_result = {"1_id": {operator: [nil, "is"], value: {old: nil, new: "1"}, field_name: "id"},
                   "2_name": {operator: [nil, "is"], value: {old: nil, new: "name"}, parent_value: {old: nil, new: "ticket_fields"}, field_name: "name"},
                   "3_asset_type_id": {operator: [nil, "is"], value: {old: nil, new: test_asset_type[1]}, field_name: "asset_type_id"},
                   "4_impact": {operator: [nil, "is"], value: {old: nil, new: Itam::Constants::IMPACT_FIELD_CHOICES[0]['value']}, field_name: "impact"},
                   "5_agent_id": {operator: [nil, "is"], value: {old: nil, new: users.name}, field_name: "agent_id"},
                   "6_user_id": {operator: [nil, "is"], value: {old: nil, new: users.name}, field_name: "user_id"},
                   "7_group_id": {operator: [nil, "is"], value: {old: nil, new: group.name}, field_name: "group_id"},
                   "8_department_id": {operator: [nil, "is"], value: {old: nil, new: department.name}, field_name: "department_id"},
                   evaluate_on: [nil, "inventory_asset_fields"], order_by: [nil, "DESC"], sort_by: [nil, "updated_at"], evaluate_type: [nil, "inventory_assets"], label_id: [nil, "1"]}
        actual_result = build_reader_changes(node_changes)
        expect(actual_result).to eq(expected_result)
      end

      it 'build reader changes with a new inventory device object' do
        device_physical_subtype = { 1 => 'physical_subtype1'}
        node_changes = [nil, {all: [{name: 'id', operator: 'is', value: "1"},
                                     {name: 'name', operator: 'is', parent_value: "ticket_fields", value: "name"},
                                     {name: 'device_type_id', operator: 'is', value: Itam::Constants::DEVICE_TYPES[0][:id].to_s},
                                     {name: 'virtualsubtype_id', operator: 'is', value: Itam::Constants::DEVICE_VIRTUAL_SUBTYPES[0][:id].to_s},
                                     {name: 'physicalsubtype_id', operator: 'is', value: device_physical_subtype.key('physical_subtype1').to_s, lookup_type: 'physical_subtypes'},
                                     {name: 'impact', operator: 'is', value: Itam::Constants::IMPACT_FIELD_CHOICES[0]['id']},
                                     {name: 'agent_id', operator: 'is', value: users.id.to_s, lookup_type: "owner_id"},
                                     {name: 'user_id', operator: 'is', value: users.id.to_s, lookup_type: "requester_id"},
                                     {name: 'group_id', operator: 'is', value: group.id.to_s, lookup_type: "group_id"},
                                     {name: 'department_id', operator: 'is', value: department.id.to_s, lookup_type: "department_id"}],
                              evaluate_on: "inventory_device_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "inventory_devices", label_id: "1"}]
        allow_any_instance_of(Itam::Services::Cmdb::PhysicalSubtypesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_physical_subtypes(device_physical_subtype))
        expected_result = {"1_id": {operator: [nil, "is"], value: {old: nil, new: "1"}, field_name: "id"},
                   "2_name": {operator: [nil, "is"], value: {old: nil, new: "name"}, parent_value: {old: nil, new: "ticket_fields"}, field_name: "name"},
                   "3_device_type_id": {operator: [nil, "is"], value: {old: nil, new: Itam::Constants::DEVICE_TYPES[0][:value]}, field_name: "device_type_id"},
                   "4_virtualsubtype_id": {operator: [nil, "is"], value: {old: nil, new: Itam::Constants::DEVICE_VIRTUAL_SUBTYPES[0][:value]}, field_name: "virtualsubtype_id"},
                   "5_physicalsubtype_id": {operator: [nil, "is"], value: {old: nil, new: device_physical_subtype[1]}, field_name: "physicalsubtype_id"},
                   "6_impact": {operator: [nil, "is"], value: {old: nil, new: Itam::Constants::IMPACT_FIELD_CHOICES[0]['value']}, field_name: "impact"},
                   "7_agent_id": {operator: [nil, "is"], value: {old: nil, new: users.name}, field_name: "agent_id"},
                   "8_user_id": {operator: [nil, "is"], value: {old: nil, new: users.name}, field_name: "user_id"},
                   "9_group_id": {operator: [nil, "is"], value: {old: nil, new: group.name}, field_name: "group_id"},
                   "10_department_id": {operator: [nil, "is"], value: {old: nil, new: department.name}, field_name: "department_id"},
                   evaluate_on: [nil, "inventory_device_fields"], order_by: [nil, "DESC"], sort_by: [nil, "updated_at"], evaluate_type: [nil, "inventory_devices"], label_id: [nil, "1"]}
        actual_result = build_reader_changes(node_changes)
        expect(actual_result).to eq(expected_result)
      end

      it 'build reader changes with a new inventory resource object' do
        node_changes = [nil, {all: [{name: 'id', operator: 'is', value: "1"},
                                     {name: 'name', operator: 'is', parent_value: "ticket_fields", value: "name"},
                                     {name: 'impact', operator: 'is', value: Itam::Constants::IMPACT_FIELD_CHOICES[0]['id']},
                                     {name: 'agent_id', operator: 'is', value: users.id.to_s, lookup_type: "owner_id"},
                                     {name: 'user_id', operator: 'is', value: users.id.to_s, lookup_type: "requester_id"},
                                     {name: 'group_id', operator: 'is', value: group.id.to_s, lookup_type: "group_id"},
                                     {name: 'department_id', operator: 'is', value: department.id.to_s, lookup_type: "department_id"}],
                              evaluate_on: "inventory_resource_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "inventory_resources", label_id: "1"}]
        expected_result = {"1_id": {operator: [nil, "is"], value: {old: nil, new: "1"}, field_name: "id"},
                   "2_name": {operator: [nil, "is"], value: {old: nil, new: "name"}, parent_value: {old: nil, new: "ticket_fields"}, field_name: "name"},
                   "3_impact": {operator: [nil, "is"], value: {old: nil, new: Itam::Constants::IMPACT_FIELD_CHOICES[0]['value']}, field_name: "impact"},
                   "4_agent_id": {operator: [nil, "is"], value: {old: nil, new: users.name}, field_name: "agent_id"},
                   "5_user_id": {operator: [nil, "is"], value: {old: nil, new: users.name}, field_name: "user_id"},
                   "6_group_id": {operator: [nil, "is"], value: {old: nil, new: group.name}, field_name: "group_id"},
                   "7_department_id": {operator: [nil, "is"], value: {old: nil, new: department.name}, field_name: "department_id"},
                   evaluate_on: [nil, "inventory_resource_fields"], order_by: [nil, "DESC"], sort_by: [nil, "updated_at"], evaluate_type: [nil, "inventory_resources"], label_id: [nil, "1"]}
        actual_result = build_reader_changes(node_changes)
        expect(actual_result).to eq(expected_result)
      end

    end

  end
  context 'updating a reader node' do
    it 'build reader changes with an existing object' do
      node_changes = [{all: [{name: "item_name", operator: "is", value: sr_item.id.to_s, field_type: "custom_dropdown", lookup_type: "requested_catalog_items"},
                              {name: "approver", operator: "is", value: users.id.to_s, lookup_type: "requester_id"},
                              {name: "agent_group", operator: "is", value: group.id.to_s, lookup_type: "group_id"},
                              {name: "location_id", operator: "is", value: location.id.to_s, lookup_type: "locations"},
      ],
                       evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "5"},
                      {all: [{name: "item_name", operator: "is", value: sr_item_two.id.to_s, field_type: "custom_dropdown", lookup_type: "requested_catalog_items"},
                              {name: "approver", operator: "is", value: users.id.to_s, lookup_type: "requester_id"},
                              # {:name=>"category", :operator=>"is", :field_type=>"default_category", :value=>"11", :rule_type=>"nested_rule", :nested_rules=>[{:name=>"sub_category", :value=>"12", :column_name=>"sub_category"}, {:name=>"item_category", :value=>"", :column_name=>"item_category"}], :nested_label=>"Software"},
                              {name: "agent_group", operator: "is", value: group_two.id.to_s, lookup_type: "group_id"},
                              {name: "location_id", operator: "is", value: location.id.to_s, lookup_type: "locations"}],
                       evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "5"}]
      result = build_reader_changes(node_changes)
      compare = {"1_item_name": {operator: "is", value: {old: sr_item.name, new: sr_item_two.name}, field_name: "item_name"},
                 # :"2_category"=>{:operator=>"is", :value=>["Software", nil, nil], :field_name=>"category"},
                 "3_agent_group": {operator: "is", value: {old: group.name, new: group_two.name}, field_name: "agent_group"}}
      expect(result).to eq(compare)
    end

    it 'updating existing asset object' do
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
      impact_map = Cmdb::CmdbHelper::BUSINESS_IMPACT_ID_VALUE.map { |item| [item[:id], item[:value]] }.to_h
      impact_id_one, impact_value_one = impact_map.first
      node_changes = [{all: [{name: "end_of_life", operator: "exactly_ago", value: "10"},
                       {name: "impact", operator: "is", value: impact_id_one.to_s}],
                       evaluate_on: "asset_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "assets", label_id: "3"},
                      {all: [{name: "end_of_life", operator: "exactly_ago", value: "10"},
                             {name: "location_id", operator: "is", value: location.id.to_s, lookup_type: "locations"}],
                       evaluate_on: "asset_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "assets", label_id: "3"}]
      result = build_reader_changes(node_changes)
      compare = {
                  "2_impact": {operator: ["is", nil], value: {old: impact_value_one, new: nil}, field_name: "impact"},
                  "3_location_id": {operator: [nil, "is"], value: {old: nil, new: location.name}, field_name: "location_id"},
      }
      expect(result).to eq(compare)
    end

    context 'reader changes for advanced itam entities' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      end

      it 'build reader changes on updating inventory asset object by replacing a field' do
        test_asset_type = { 1 => 'asset_type1'}
        node_changes = [{all: [{name: 'id', operator: 'is', value: "1"},
                         {name: 'impact', operator: 'is', value: Itam::Constants::IMPACT_FIELD_CHOICES[0]['id']}],
                         evaluate_on: "inventory_asset_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "inventory_assets", label_id: "1"},
                         {all: [{name: 'id', operator: 'is', value: "1"},
                         {name: 'asset_type_id', operator: 'is', value: test_asset_type.key('asset_type1').to_s, lookup_type: 'asset_types'}],
                         evaluate_on: "inventory_asset_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "inventory_assets", label_id: "1"}]
        allow_any_instance_of(Itam::Services::Cmdb::AssetTypesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_asset_types(test_asset_type))
        expected_result = {
                            "2_impact": {operator: ["is", nil], value: {old: "Low", new: nil}, field_name: "impact"},
                            "3_asset_type_id": {operator: [nil, "is"], value: {old: nil, new: test_asset_type[1]}, field_name: "asset_type_id"}
                         }
        actual_result = build_reader_changes(node_changes)
        expect(actual_result).to eq(expected_result)
      end

      it 'build reader changes on updating inventory asset object by removing a field' do
        node_changes = [{all: [{name: 'id', operator: 'is', value: "1"},
                         {name: 'impact', operator: 'is', value: Itam::Constants::IMPACT_FIELD_CHOICES[0]['id']}],
                         evaluate_on: "inventory_asset_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "inventory_assets", label_id: "1"},
                         {all: [{name: 'id', operator: 'is', value: "1"}],
                         evaluate_on: "inventory_asset_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "inventory_assets", label_id: "1"}]
        expected_result = {"2_impact": {operator: ["is", nil], value: {old: Itam::Constants::IMPACT_FIELD_CHOICES[0]['value'], new: nil}, field_name: "impact"}}
        actual_result = build_reader_changes(node_changes)
        expect(actual_result).to eq(expected_result)
      end

      it 'build reader changes on updating inventory device object by replacing a field' do
        device_physical_subtype = { 1 => 'physical_subtype1'}
        node_changes = [{all: [{name: 'id', operator: 'is', value: "1"},
                         {name: 'device_type_id', operator: 'is', value: Itam::Constants::DEVICE_TYPES[0][:id].to_s}],
                         evaluate_on: "inventory_device_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "inventory_devices", label_id: "1"},
                         {all: [{name: 'id', operator: 'is', value: "1"},
                         {name: 'physicalsubtype_id', operator: 'is', value: device_physical_subtype.key('physical_subtype1').to_s, lookup_type: 'physical_subtypes'}],
                         evaluate_on: "inventory_device_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "inventory_devices", label_id: "1"}]
        allow_any_instance_of(Itam::Services::Cmdb::PhysicalSubtypesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_physical_subtypes(device_physical_subtype))
        expected_result = {
                            "2_device_type_id": {operator: ["is", nil], value: {old: Itam::Constants::DEVICE_TYPES[0][:value], new: nil}, field_name: "device_type_id"},
                            "3_physicalsubtype_id": {operator: [nil, "is"], value: {old: nil, new: device_physical_subtype[1]}, field_name: "physicalsubtype_id"}
                          }
        actual_result = build_reader_changes(node_changes)
        expect(actual_result).to eq(expected_result)
      end

      it 'build reader changes on updating inventory device object by removing a field' do
        node_changes = [{all: [{name: 'id', operator: 'is', value: "1"},
                         {name: 'device_type_id', operator: 'is', value: Itam::Constants::DEVICE_TYPES[0][:id].to_s}],
                         evaluate_on: "inventory_device_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "inventory_devices", label_id: "1"},
                         {all: [{name: 'id', operator: 'is', value: "1"}],
                         evaluate_on: "inventory_device_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "inventory_devices", label_id: "1"}]
        expected_result = {
                            "2_device_type_id": {operator: ["is", nil], value: {old: Itam::Constants::DEVICE_TYPES[0][:value], new: nil}, field_name: "device_type_id"},
                          }
        actual_result = build_reader_changes(node_changes)
        expect(actual_result).to eq(expected_result)
      end

      it 'build reader changes on updating inventory resource object' do
        node_changes = [{all: [{name: 'id', operator: 'is', value: "1"},
                         {name: 'impact', operator: 'is', value: Itam::Constants::IMPACT_FIELD_CHOICES[0]['id']}],
                         evaluate_on: "inventory_resource_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "inventory_resources", label_id: "1"},
                         {all: [{name: 'id', operator: 'is', value: "1"},
                         {name: 'user_id', operator: 'is', value: users.id.to_s, lookup_type: "requester_id"}],
                         evaluate_on: "inventory_resource_fields", order_by: "DESC", sort_by: "updated_at", evaluate_type: "inventory_resources", label_id: "1"}]
        expected_result = {
                            "2_impact": {operator: ["is", nil], value: {old: Itam::Constants::IMPACT_FIELD_CHOICES[0]['value'], new: nil}, field_name: "impact"},
                            "3_user_id": {operator: [nil, "is"], value: {old: nil, new:  users.name}, field_name: "user_id"}
                          }
        actual_result = build_reader_changes(node_changes)
        expect(actual_result).to eq(expected_result)
      end

    end

    it 'build reader changes with an existing dropdown and dependent object with no changes' do
      field_name_one, _, choices_ids_one = extract_dependent_dd_field_data(@dummy_entity, 'bo_dependent_dd_one')
      node_changes = [{all: [{name: field_name_one, operator: "is", field_type: "nested_field", value: choices_ids_one[0], rule_type: "nested_rule",
                               nested_rules: [{name: "dependent_level2", value: choices_ids_one[1], column_name: "dependent_level2"},
                                               {name: "dependent_level3", value: choices_ids_one[2], column_name: "dependent_level3"}], nested_label: "category 1"}],
                              evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "10"},
                        {all: [{name: field_name_one, operator: "is", field_type: "nested_field", value: choices_ids_one[0], rule_type: "nested_rule",
                                 nested_rules: [{name: "dependent_level2", value: choices_ids_one[1], column_name: "dependent_level2"},
                                                 {name: "dependent_level3", value: choices_ids_one[2], column_name: "dependent_level3"}], nested_label: "category 1"}],
                                evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "10"}
                             ]
      result = build_reader_changes(node_changes)
      expect(result).to eq({})
    end

    it 'build reader changes detects sub-level nested dropdown change when top-level value is unchanged' do
      field_name_one, _, choices_ids_one = extract_dependent_dd_field_data(@dummy_entity, 'bo_dependent_dd_one')
      old_snap = {all: [{name: field_name_one, operator: "is", field_type: "nested_field", value: choices_ids_one[0], rule_type: "nested_rule",
                          nested_rules: [{name: "dependent_level2", value: choices_ids_one[1], column_name: "dependent_level2"},
                                          {name: "dependent_level3", value: choices_ids_one[2], column_name: "dependent_level3"}], nested_label: "category 1"}],
                   evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "10"}
      new_snap = {all: [{name: field_name_one, operator: "is", field_type: "nested_field", value: choices_ids_one[0], rule_type: "nested_rule",
                          nested_rules: [{name: "dependent_level2", value: choices_ids_one[1], column_name: "dependent_level2"},
                                          {name: "dependent_level3", value: 99999, column_name: "dependent_level3"}], nested_label: "category 1"}],
                   evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "10"}
      result = build_reader_changes([old_snap, new_snap])
      entry = result[:"1_#{field_name_one}"]
      expect(entry).to be_present, "Expected sub-level nested dropdown change to be traced"
      expect(entry[:value]).to be_a(Hash)
      expect(entry[:value][:old]).not_to eq(entry[:value][:new])
    end

    it 'build reader changes with an existing dropdown and dependent object with different name' do
      field_name_one, choices_one, choices_ids_one = extract_dependent_dd_field_data(@dummy_entity, 'bo_dependent_dd_one')
      field_name_two, _, _ = extract_dependent_dd_field_data(@dummy_entity, 'bo_dependent_dd_two')
      node_changes = [{all: [{name: field_name_one, operator: "is", field_type: "nested_field", value: choices_ids_one[0], rule_type: "nested_rule",
                               nested_rules: [{name: "dependent_level2", value: choices_ids_one[1], column_name: "dependent_level2"},
                                               {name: "dependent_level3", value: choices_ids_one[2], column_name: "dependent_level3"}], nested_label: "category 1"}],
                       evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "10"},
                      {all: [{name: field_name_two, operator: "is", field_type: "nested_field", value: choices_ids_one[0], rule_type: "nested_rule",
                               nested_rules: [{name: "dependent_level2", value: choices_ids_one[1], column_name: "dependent_level2"},
                                               {name: "dependent_level3", value: choices_ids_one[2], column_name: "dependent_level3"}], nested_label: "category 2"}],
                       evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "10"}
      ]
      result = build_reader_changes(node_changes)
      entry1 = result[:"1_#{field_name_one}"]
      expect(entry1).to include(operator: ["is", nil], value: {old: choices_one, new: nil}, field_name: field_name_one)
      expect(entry1).to include(:field_type, :nested_label, :nested_rules, :rule_type)
      entry2 = result[:"2_#{field_name_two}"]
      expect(entry2).to include(operator: [nil, "is"], value: {old: nil, new: choices_one}, field_name: field_name_two)
      expect(entry2).to include(:field_type, :nested_label, :nested_rules, :rule_type)
    end

    it 'build reader changes with existing custom identifier dependent fields with no changes' do
      lego_records = create_lego_records(@test_bo)
      lego_stub_records = LegoEntityFaker.lego_entity_records(@test_bo.lego_entity_id, lego_records)
      allow(Account.current.business_objects).to receive(:find_by).and_return(@test_bo)
      allow(Lego::LegoEntity).to receive(:find).and_return(@dummy_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(lego_stub_records)
      node_changes = [{all: [{name: "bo_custom_identifier", operator: "is", value: "90_9", lookup_type: "custom_objects"}],
                       evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "9"},
                      {all: [{name: "bo_custom_identifier", operator: "is", value: "90_9", lookup_type: "custom_objects"}],
                            evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "9"}]
      result = build_reader_changes(node_changes)
      expect(result).to eq({})
    end

    it 'build reader changes with existing parent_value field' do
      node_changes = [{all: [{name: "item_name", operator: "is", parent_value: "service_request_fields", value: "requested_catalog_items"}],
                       evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "12"},
                      {all: [{name: "item_name", operator: "is", parent_value: "service_request_fields", value: "requested_for", field_type: "custom_dropdown"}],
                       evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "12"}]
      result = build_reader_changes(node_changes)
      compare = {"1_item_name": {operator: "is", parent_value: "service_request_fields", value: {old: "requested_catalog_items", new: "requested_for"}, field_name: "item_name"}}
      expect(result).to eq(compare)
    end

    it 'build reader changes with existing reader parent' do
      node_changes = [{all: [{name: "bo_display_id", operator: "is", parent_value: "R1 - Read from simple_object", value: "bo_display_id", parent_node_id: 60001, parent_type: "reader"}],
                       evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "2"},
                      {all: [{name: "bo_display_id", operator: "is", parent_value: "R1 - Read from simple_object", value: "text", parent_node_id: 60001, parent_type: "reader"}],
                       evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "2"}]
      result = build_reader_changes(node_changes)
      compare = {"1_reader": {field_name: "bo_display_id", operator: "is", parent_value: "R1 - Read from simple_object", value: {new: "text", old: "bo_display_id"}}}
      expect(result).to eq(compare)
    end

    it 'build reader changes with existing custom identifier' do
      lego_stub_records = LegoEntityFaker.lego_entity_records(@test_bo.lego_entity_id, [])
      allow(Account.current.business_objects).to receive(:find_by).and_return(@test_bo)
      allow(Lego::LegoEntity).to receive(:find).and_return(@dummy_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(lego_stub_records)
      node_changes = [{all: [{name: "bo_custom_identifier", operator: "is", parent_value: "ticket_fields", value: "responder_id"}],
                       evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "5"},
                      {all: [{name: "number", operator: "is", value: "2"}],
                       evaluate_on: @test_bo.id.to_i, order_by: "DESC", sort_by: "bo_updated_at", evaluate_type: "custom_objects", label_id: "5"}]
      result = build_reader_changes(node_changes)
      compare = {"1_bo_custom_identifier": {operator: ["is", nil], value: {old: "responder_id", new: nil}, parent_value: {old: "ticket_fields", new: nil}, field_name: "bo_custom_identifier"},
                 "2_number": {operator: [nil, "is"], value: {old: nil, new: "2"}, field_name: "number"}}
      expect(result).to eq(compare)
    end
  end
end

def lego_field_with_ticket_cat_dd
  ticket_category_field = Account.current.ticket_fields.category_field
  lego_field = LegoEntityFaker.lego_entity_field(:section, {
    'field_id' => ticket_category_field.id,
    'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:ticket],
    'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd]
  })

  lego_field.instance_variable_set('@fields', [
    LegoEntityFaker.lego_entity_field(:auto_complete, {}),
    LegoEntityFaker.lego_entity_field(:auto_complete, {}),
    LegoEntityFaker.lego_entity_field(:auto_complete, {})
  ])
  lego_field.name = "bo_dropdown_category_dependent"
  lego_field
end

def lego_field_with_sr_drop(field_type = :drop_down)
  category = create_service_category(nil, account_id: Account.current.id)
  @catalog_item = create_service_item_with_all_custom_fields(category.id)
  @sr_field = @catalog_item.fields.find { |field| field.field_type.eql?('custom_dropdown') }
  lego_field = LegoEntityFaker.lego_entity_field(:section, {
    'catalog_item_id' => @catalog_item.id,
    'field_id' => @sr_field.id,
    'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:service_item],
    'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[field_type]
  })
  lego_field.name = "bo_dropdown_service_request_#{field_type}"
  lego_field
end

def lego_field_with_ticket_dropdown(module_name)
  lego_field = LegoEntityFaker.lego_entity_field(:section, {
    'field_id' => Account.current.ticket_fields.detect { |field| field.name.eql?(module_name) }.id,
    'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:ticket],
    'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
  })
  lego_field.name = "bo_dropdown_#{module_name}"
  lego_field
end
def lego_field_with_dependent_dd(field_name)
  @dependent_dd_field = create_dependent_custom_field(['Get Smart', 'Pursuit of Happiness', 'Armaggedon'])
  lego_field = LegoEntityFaker.lego_entity_field(:section, {
    'field_id' => @dependent_dd_field.id,
    'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:ticket],
    'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:dependent_dd]
  })
  lego_field.name = field_name
  lego_field
end

def lego_field_with_requester_dropdown
  language_field = @account.contact_form.fields.detect { |f| f.name == 'language' } # language or timezone can be used
  lego_field = LegoEntityFaker.lego_entity_field(:section, {
    'field_id' => language_field.id,
    'source_id' => Itil::BusinessObject::BoConstants::DD_SOURCE_ID_BY_NAME[:requester],
    'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]
  })
  lego_field.name = "bo_dropdown_requester_language"
  lego_field
end

def lego_field_with_custom_identifier_lookup
  lego_field = LegoEntityFaker.lego_entity_field(:relationship, {
      'source_id' => Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:custom_object],
      'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete],
      'custom_object_id' => Faker::Number.number(digits: 2)
    })
  lego_field.name = "bo_custom_identifier"
  lego_field
end

def lego_with_with_invalid_field_type
  lego_field = LegoEntityFaker.lego_entity_field(:relationship, {
    'source_id' => Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:custom_object],
    'field_type' => -1,
    'field_id' => 1
  })
  lego_field.name = "bo_invalid_field"
  lego_field
end

def lego_with_with_invalid_source_id
  lego_field = LegoEntityFaker.lego_entity_field(:relationship, {
    'source_id' => -2,
    'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down],
    'field_id' => 1
  })
  lego_field.name = "bo_invalid_source"
  lego_field
end

def spec_create_lego_entity(options)
  field_types = %i(text number)
  lego_entity = LegoEntityFaker.lego_entity(field_types)
  lego_entity.form_options[:fs_identity_fields] = 'text'
  lego_fields = [
    lego_field_with_ticket_cat_dd,
    lego_field_with_sr_drop(:drop_down),
    lego_field_with_ticket_dropdown('priority'),
    lego_field_with_ticket_dropdown('ticket_type'),
    lego_field_with_dependent_dd("bo_dependent_dd_one"),
    lego_field_with_dependent_dd("bo_dependent_dd_two"),
    lego_field_with_requester_dropdown,
    lego_field_with_custom_identifier_lookup,
    lego_with_with_invalid_field_type,
    lego_with_with_invalid_source_id
  ]
  if options
    options[:field_list].each do |field_name|
      lego_field = LegoEntityFaker.lego_entity_field(:auto_complete, {
        'field_type' => '1',
        'field_id' => nil,
        'source_id' => '0'
      })
      lego_field.name = field_name
      lego_fields.push(lego_field)
    end
  end

  lego_entity.instance_variable_set('@fields', lego_entity.fields + lego_fields)
  lego_entity
end

def spec_create_bo_with_all_field_types(options = {})
  bo_params = {
    'title' => Faker::Name.name,
    'description' => Faker::Name.name,
    'id_field' => true
  }
  business_object = Account.current.business_objects.new(bo_params)
  lego_entity = spec_create_lego_entity(options)
  business_object.lego_entity_id = lego_entity.id
  business_object.save
  business_object.instance_variable_set('@lego_entity', lego_entity)
  [business_object, lego_entity]
end

def create_lego_records(business_object)
  record = {}
  business_object.lego_fields.each do |lego_field|
    if lego_field.type.eql?('NUMBER')
      record['bo_display_id'] = 1
    elsif lego_field.type.eql?('TEXT')
      record['text'] = 'dummy'
    end
  end
  [record]
end

def create_dropdown_field_data(entity, field_name, choices, field_type = 'dropdown')
  field_name = entity.fields.find { |field| field.name.eql?(field_name) }.name
  if field_type == 'dependent_dd'
    dropdown_field = create_multiselect_dropdown_field({'field_alias': field_name, 'choices': choices})
  elsif field_type == 'dropdown'
    dropdown_field = create_dropdown_field({'field_alias': field_name,  'choices': choices})
  end
  value = dropdown_field.picklist_values.first.value
  value_id = dropdown_field.picklist_values.first.position
  [field_name, value, value_id]
end
def extract_service_item_field_data(entity, field_name)
  field_name = entity.fields.find { |field| field.name.eql?(field_name) }.name
  choices = [@sr_field.choices[0].api_name, @sr_field.choices[1].api_name, @sr_field.choices[2].api_name]
  choices_ids = [@sr_field.choices[0].id, @sr_field.choices[1].id, @sr_field.choices[2].id]
  [field_name, choices, choices_ids]
end

def extract_dependent_dd_field_data(entity, field_name)
  field_name = entity.fields.find { |field| field.name.eql?(field_name) }.name
  if field_name.include?('category')
    category_picklist_values = Account.current.category_picklist_values
    choice1 = category_picklist_values.first
    choice2 = choice1.sub_picklist_values.first
    choice3 = choice2.item_picklist_values.first
  else
    lvl1_ticket_field = @dependent_dd_field
    _ = lvl1_ticket_field.nested_fields.first
    _ = lvl1_ticket_field.nested_fields.last
    choice1 = lvl1_ticket_field.picklist_values.first
    choice2 = choice1.picklist_values.first
    choice3 = choice2.picklist_values.first
  end
  [field_name, choice3.api_name.split("::").map(&:capitalize), [choice1.display_id, choice2.display_id, choice3.display_id]]
end

def extract_requester_data(entity, field_name)
  field_name = entity.fields.find { |field| field.name.eql?(field_name) }.name
  choices = Account.current.contact_form.fields.find { |field| field.name == "language" }.choices
  [field_name, choices[0][:name], choices[0][:value]]
end
