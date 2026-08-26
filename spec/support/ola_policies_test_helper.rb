# frozen_string_literal: true
require_relative 'groups_test_helper'
require_relative 'departments_test_helper'
module OlaPoliciesTestHelper
  include GroupsTestHelper
  include DepartmentsTestHelper

  POLICY_TYPE_OLA = 1
  PARENT_ENTITY_VALUE_TO_KEY_MAP = { 'ticket' => 0,
                                     'problem' => 1,
                                     'change' => 2,
                                     'release' => 3 }.freeze
  TICKET = 'ticket'
  PROBLEM = 'problem'
  CHANGE = 'change'
  RELEASE = 'release'
  MAX_LIMIT_PER_MODULE = 3
  PARENT_ENTITY_KEY_TO_VALUE_MAP = PARENT_ENTITY_VALUE_TO_KEY_MAP.map { |k, v| [v, k] }.to_h.freeze
  USER_PLACE_HOLDER = { agent_assigned: 0,
                        reporting_manager: -1,
                        agent_assigned_in_parent_entity: -2,
                        reporting_manager_of_agent_assigned_in_parent_entity: -3 }.freeze

  def prepare_create_ola_policy_from_options(options)
    is_default = options[:is_default] || false
    parent_entity = PARENT_ENTITY_VALUE_TO_KEY_MAP[options[:parent_entity]] || PARENT_ENTITY_VALUE_TO_KEY_MAP['ticket']
    active = options[:active].nil? ? true : options[:active]
    if options[:escalation].blank?
      agent = add_agent_to_account(Account.current, { role: Role.find_by(name: 'Account Admin').id, active: true })
      group = create_group(Account.current)
      options[:escalations] = { resolution: { 1 => { time: 3600, agents_id: [agent.id], ag_list: [group.id] } } }
    end
    escalation_data_for_db = options[:escalation]
    name = options[:name] || Faker::Lorem.characters(number: 30)
    conditions = options[:conditions] || dummy_conditions
    [is_default, parent_entity, active, escalation_data_for_db, name, conditions]
  end

  def create_ola_policy(options = {})
    is_default, parent_entity, active, escalation_data_for_db, name, conditions = prepare_create_ola_policy_from_options(options)
    ola_policy = FactoryBot.build(:ola_policies, name: name, description: Faker::Lorem.paragraph, account_id: @account.id,
                                   is_default: is_default, conditions: conditions,
                                   parent_entity: parent_entity, active: active,
                                   policy_type: POLICY_TYPE_OLA,
                                   escalations: escalation_data_for_db,
                                   workspace_id: options[:workspace_id] || Workspace.primary_workspace_display_id)
    ola_policy.save(validate: options[:validate] || false)
    ola_details = FactoryBot.build(:ola_details, resolution_time: 900, account_id: @account.id, override_bhrs: 'false',
                                    escalation_enabled: '1', sla_policy_id: ola_policy.id)
    ola_details.save(validate: false)
    ola_policy.reload
  end

  def clean_default_olas_and_create_deactivated_default_ola(parent_entity_key_string)
    default_ola_scoper.destroy_all
    create_ola_policy({ is_default: true,
                        active: false,
                        parent_entity: parent_entity_key_string })
  end

  def default_ola_scoper
    Account.current.default_olas
  end

  def ola_policies_index_pattern(ola_policies_array)
    ola_policies_list = []
    ola_policies_array.each do |ola_policy|
      ola_policies_list << ola_policy_index_pattern(ola_policy)
    end
    {
      ola_policies: ola_policies_list
    }
  end

  def ola_policy_index_pattern(ola_policy)
    index_response = {
      id: ola_policy.id,
      name: ola_policy.name,
      position: ola_policy.position,
      is_default: ola_policy.is_default,
      active: ola_policy.active,
      parent_entity: PARENT_ENTITY_KEY_TO_VALUE_MAP[ola_policy.parent_entity],
      description: ola_policy.description,
      workspace_id: ola_policy.workspace_id,
      workspace: WorkspaceBlueprint.render_as_hash(ola_policy.workspace, view: :workspace_association)
    }
    index_response[:disable] = :can_default_policy_be_disabled? if ola_policy.workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID && ola_policy.is_default
    index_response
  end

  def ola_policy_show_pattern(ola_policy, options = {})
    ola_detail = ola_policy.ola_details.first
    ola_target = { escalation_enabled: ola_detail.escalation_enabled,
                   resolve_within: ola_detail.resolution_time,
                   business_hours: !ola_detail.override_bhrs,
                   resolution_time_unit: ola_detail.resolution_time_unit }
    index_pattern = ola_policy_index_pattern(ola_policy)
    options[:escalation_response] = {} if options[:escalation_response].blank?
    show_pattern = { ola_policy: {
      deleted: ola_policy.deleted,
      applicable_to: dummy_conditions,
      escalation: options[:escalation_response],
      ola_targets: [ola_target],
      created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
    } }
    show_pattern[:ola_policy][:workspace_id] = ola_policy.workspace_id
    show_pattern[:ola_policy].update(index_pattern)
    show_pattern[:ola_policy].delete(:workspace)
    show_pattern
  end

  def dummy_conditions
    {
      "any": [
        {
          "value": 20,
          "operator": 'greater than',
          "evaluate_on": 'ticket',
          "name": 'exercitation proident'
        },
        {
          "operator": 'greater than or equal to',
          "name": 'labore ad minim ullamco Lorem',
          "value": 1,
          "evaluate_on": 'ticket'
        }
      ]
    }
  end

  def load_payload_examples
    payload_examples_file = File.read('spec/support/ola_controller_payload_examples.json')
    JSON.parse(payload_examples_file)
  end

  def department_conditions(module_name = TICKET, department = get_department)
    { all: [
        {
          name: 'department_id',
          operator: 'is',
          value: department.id,
          evaluate_on: module_name
        }
      ]
    }.deep_stringify_keys!
  end

  def get_department
    @dep = @dep || Account.current.departments.first || create_department
  end

  def prepare_ola_policies_in_db_for_reorder_test(count_of_rule_based_policies_to_be_created)
    primary_ws = Workspace.primary_workspace.make_current
    parent_entity_module_names = PARENT_ENTITY_VALUE_TO_KEY_MAP.keys
    default_ola_policies = parent_entity_module_names.each_with_object([]) do |name, result_array|
      result_array << create_ola_policy(parent_entity: name, is_default: true, workspace_id: primary_ws.display_id)
    end
    ola_policies = (4..count_of_rule_based_policies_to_be_created).each_with_object([]) do |_key, result_array|
      result_array << create_ola_policy(parent_entity: parent_entity_module_names.sample, workspace_id: primary_ws.display_id)
    end

    default_ola_policies + ola_policies
  end

  def get_map_of_id_to_position_from(ola_policies)
    ola_policies.each_with_object({}) { |policy, reorder_params| reorder_params[policy.id.to_s] = policy.position }
  end

  def get_reorder_params
    ola_policies = prepare_ola_policies_in_db_for_reorder_test(10)
    first_policy = ola_policies[0]
    second_policy = ola_policies[1]
    ordered_list_param = get_map_of_id_to_position_from ola_policies
    initial_list_param = get_map_of_id_to_position_from ola_policies
    first_policy_past_position = first_policy.position
    second_policy_past_position = second_policy.position
    ordered_list_param[first_policy.id.to_s] = second_policy.position
    ordered_list_param[second_policy.id.to_s] = first_policy.position
    [{ reorderlist: ordered_list_param, reordered_items: [first_policy.id, second_policy.id, ola_policies[4].id], initial_items_position: initial_list_param }, first_policy, second_policy, first_policy_past_position, second_policy_past_position]
  end

  def get_reorder_heavy_shuffled_params(ola_policies_ids)
    ola_policies_array = Account.current.reload.ola_policies.shuffle
    ola_count = ola_policies_ids.size
    assert_equal ola_count, Account.current.ola_policies.count
    map_of_reorder_list = (0..(ola_count - 1)).each_with_object({}) do |index, map_of_reorder_list|
      map_of_reorder_list[ola_policies_ids[index]] = ola_policies_array[index].position
    end
    { reorderlist: map_of_reorder_list, reordered_items:  ola_policies_ids.map(&:to_i), initial_items_position: map_of_reorder_list }
  end

  def assert_no_duplicate_positions_in_reorder_response
    response_hash = assert_and_get_response_hash
    assert_not_nil response_hash[:ola_policies]
    positons = response_hash[:ola_policies].map { |x| x[:position] }
    duplicate_positions = positons.find_all { |val| positons.rindex(val) != positons.index(val) }.uniq
    assert_empty duplicate_positions
  end

  def expect_no_duplicate_positions_in_reorder_response
    response_hash = expect_and_get_response_hash
    expect(response_hash[:ola_policies]).not_to be_nil
    positons = response_hash[:ola_policies].map { |x| x[:position] }
    duplicate_positions = positons.find_all { |val| positons.rindex(val) != positons.index(val) }.uniq
    expect(duplicate_positions).to be_empty
  end

  def assert_reorder_exact_positions(response_hash, first_policy, first_policy_past_position, second_policy, second_policy_past_position)
    map_of_id_to_response = response_hash[:ola_policies].index_by { |x| x[:id] }
    assert map_of_id_to_response[first_policy.id][:position].eql? second_policy_past_position
    assert map_of_id_to_response[second_policy.id][:position].eql? first_policy_past_position
    assert first_policy.reload.position.eql? second_policy_past_position
    assert second_policy.reload.position.eql? first_policy_past_position
  end

  def expected_escalation_response(agent, group)
    {
      "resolution": [
        {
          "level": 1,
          "escalation_when": 'after',
          "escalation_time": 5400,
          "agents": [{ "id": agent.id, "name": agent.name }],
          "groups": [{ "id": group.id, "name": group.name }]
        },
        {
          "level": 2,
          "escalation_when": 'before',
          "escalation_time": 3600,
          "agents": [
            { "id": agent.id, "name": agent.name },
            { "id": -3, "name": 'Reporting manager of Ticket assignee' }, { "id": -2, "name": 'Ticket assignee' }, { "id": -1, "name": 'Reporting Manager' }, { "id": 0, "name": 'Assigned Agent' },
          ]
        }
      ]
    }
  end

  def ola_created_in_db?(ws_id = nil)
    response_hash = assert_and_get_response_hash(201)
    assert_not_nil response_hash[:ola_policy]
    assert_not_nil response_hash[:ola_policy][:id]
    assert_equal(response_hash[:ola_policy][:workspace_id], ws_id) if ws_id
    Account.current.ola_policies.where(id: response_hash[:ola_policy][:id]).size.eql? 1
  end

  def ola_created_in_db_spec?(ws_id = nil)
    response_hash = expect_and_get_response_hash(201)
    expect(response_hash[:ola_policy]).not_to be_nil
    expect(response_hash[:ola_policy][:id]).not_to be_nil
    assert_equal(response_hash[:ola_policy][:workspace_id], ws_id) if ws_id
    Account.current.ola_policies.where(id: response_hash[:ola_policy][:id]).size.eql? 1
  end

  def assert_field_data
    response_hash = assert_and_get_response_hash
    assert response_hash.size.eql? 2
  end

  def expect_field_data
    response_hash = expect_and_get_response_hash
    assert response_hash.size.eql? 2
  end

  def assert_and_get_response_hash(status = 200)
    assert_response status
    assert_not_nil response
    response_hash = JSON.parse(response.body)
    assert_not_nil response_hash
    response_hash.deep_symbolize_keys! rescue nil
    response_hash
  end

  def expect_and_get_response_hash(status = 200)
    assert_response status
    expect(response).not_to be_nil
    response_hash = JSON.parse(response.body)
    expect(response_hash).not_to be_nil
    response_hash.deep_symbolize_keys! rescue nil
    response_hash
  end

  def setup_data_for_default_policy_error
    primary_ws = Workspace.primary_workspace.make_current
    default_ola = create_ola_policy({ is_default: true,
                                      active: false,
                                      workspace_id: primary_ws.id })
    custom_ola_policy = create_ola_policy
    [default_ola, custom_ola_policy].each { |policy| ActiveRecord::Base.connection.execute("update sla_policies set name=null where id=#{policy.id}") }
    assert_nil default_ola.reload.name
    assert_nil custom_ola_policy.reload.name
    [default_ola, custom_ola_policy]
  end

  def assert_update_ola_details_response(ola_policy)
    response_hash = assert_and_get_response_hash
    ola_target = response_hash[:ola_policy][:ola_targets].first
    assert ola_target[:escalation_enabled].eql? false
    assert ola_target[:business_hours].eql? false
    ola_policy.reload
    assert ola_policy.ola_details.first.override_bhrs
    assert_not ola_policy.ola_details.first.escalation_enabled
  end

  def expect_update_ola_details_response(ola_policy)
    response_hash = expect_and_get_response_hash
    ola_target = response_hash[:ola_policy][:ola_targets].first
    assert ola_target[:escalation_enabled].eql? false
    assert ola_target[:business_hours].eql? false
    ola_policy.reload
    assert ola_policy.ola_details.first.override_bhrs
    expect(ola_policy.ola_details.first.escalation_enabled).to be_falsey
  end
end
