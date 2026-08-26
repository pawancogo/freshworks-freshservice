# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('spec/support/task_esm_field_helper.rb')

RSpec.describe ApiOlaPoliciesController, type: :controller, v2_controller: true do
  routes { Sla::Engine.routes }
  include OlaPoliciesTestHelper
  include WorkspaceTestHelper
  include TaskEsmFieldHelper

  before do
    setup
  end

  before_all do
    Account.current.features.customer_olas.create
    Account.current.ola_policies.destroy_all
    load_payload_examples.each do |key, value|
      instance_variable_set(('@' + key), value)
    end
  end

  it 'index ola policies' do
    (1..2).each { create_ola_policy }
    get(:index, controller_params)
    assert_response(200)
    match_json(ola_policies_index_pattern(Account.current.ola_policies.all_policies))
  end
  it 'show ola policy' do
    options = Hash.new
    primary_ws = Workspace.primary_workspace.make_current
    ws_info = {
      workspace_info: [
        { workspace_id: primary_ws.display_id, observer_of: [], roles: [] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    group = create_group(Account.current)
    options[:workspace_id] = primary_ws.display_id
    options[:escalation] = { resolution: ({ 1 => ({ time: 5400, agents_id: ([agent.id]), ag_list: ([group.id]) }), 2 => ({ time: -3600, agents_id: ([agent.id, ::OlaPoliciesTestHelper::USER_PLACE_HOLDER[:agent_assigned], ::OlaPoliciesTestHelper::USER_PLACE_HOLDER[:reporting_manager], ::OlaPoliciesTestHelper::USER_PLACE_HOLDER[:agent_assigned_in_parent_entity], ::OlaPoliciesTestHelper::USER_PLACE_HOLDER[:reporting_manager_of_agent_assigned_in_parent_entity]]) }) }) }
    ola_policy = create_ola_policy(options)
    params = controller_params[:params].merge(id: ola_policy.id)
    get(:show, params: params)
    assert_response(200)
    ola_policy_show_response_pattern = ola_policy_show_pattern(ola_policy)
    ola_policy_show_response_pattern[:ola_policy][:escalation] = expected_escalation_response(agent, group)
    match_json(ola_policy_show_response_pattern)
  end
  it 'create ola policy with parent entity ticket' do
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_TICKET))
    expect(ola_created_in_db_spec?).to(eq(true))
  end
  it 'create ola policy with parent entity problem' do
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_PROBLEM))
    expect(ola_created_in_db_spec?).to(eq(true))
  end
  it 'create ola policy with parent entity change' do
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_CHANGE))
    expect(ola_created_in_db_spec?).to(eq(true))
  end
  it 'create ola policy with parent entity release' do
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_RELEASE))
    expect(ola_created_in_db_spec?).to(eq(true))
  end
  it 'create ola policy with missing escalation' do
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_MISSING_ESCALATION))
    expect(ola_created_in_db_spec?).to(eq(true))
  end
  it 'create ola policy with nil escalation' do
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_NIL_ESCALATION))
    expect(ola_created_in_db_spec?).to(eq(true))
  end
  it 'name unqiness in ola policy create' do
    primary_ws = Workspace.primary_workspace.make_current
    create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::TICKET), name: @OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_TICKET['name'], workspace_id: primary_ws.display_id)
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_TICKET))
    assert_response(400)
  end
  it 'name unqiness in ola policy update' do
    primary_ws = Workspace.primary_workspace.make_current
    ticket_task_ola = create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::TICKET), workspace_id: primary_ws.display_id)
    create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::TICKET), name: @OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_TICKET['name'], workspace_id: primary_ws.display_id)
    put(:update, construct_params({ id: ticket_task_ola.id }, name: @OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_TICKET['name']))
    assert_response(400)
  end
  it 'global workspace ola policy index api responce result should be return the disable key' do
    primary_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    primary_ws.make_current
    ticket_default_ola_policy = create_ola_policy(is_default: true, parent_entity: (::OlaPoliciesTestHelper::TICKET), workspace_id: primary_ws.display_id)
    activated_custom_ola_policy = create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::TICKET), workspace_id: primary_ws.display_id)
    expect(activated_custom_ola_policy.active).to be_truthy
    expect(ticket_default_ola_policy.active).to be_truthy
    get(:index, controller_params)
    assert_response(200)
    response_hash = expect_and_get_response_hash
    expect(response_hash[:ola_policies][1][:disable]).to(eq(true))
  end
  it 'local workspace ola policy index api responce should not return the disable key' do
    begin
      (
      allow(@controller).to(receive(:check_privilege).and_return(true))
      local_ws = create_workspace(template_type: Workspace::TEMPLATE_TYPE[:hr], display_id: 2)
      create_ola_policy(workspace_id: local_ws.display_id)
      get(:index, params: controller_params[:params].merge!(workspace_id: local_ws.display_id))
      assert_response(200)
      response_hash = expect_and_get_response_hash
      expect(response_hash[:ola_policies][0][:disable]).to(be_nil))
    ensure

    end
  end
  it 'create ola policy with parent entity ticket should also activate deactivated default parent policy' do
    clean_default_olas_and_create_deactivated_default_ola(::OlaPoliciesTestHelper::TICKET)
    where_clause = { parent_entity: ::OlaPoliciesTestHelper::PARENT_ENTITY_VALUE_TO_KEY_MAP[::OlaPoliciesTestHelper::TICKET] }
    expect(default_ola_scoper.inactive.where(where_clause).size.eql?(1)).to(eq(true))
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_TICKET))
    expect(ola_created_in_db_spec?).to(eq(true))
    expect(default_ola_scoper.active.where(where_clause).size.eql?(1)).to(eq(true))
  end
  it 'create ola policy with parent entity problem should also activate deactivated default parent policy' do
    clean_default_olas_and_create_deactivated_default_ola(::OlaPoliciesTestHelper::PROBLEM)
    where_clause = { parent_entity: ::OlaPoliciesTestHelper::PARENT_ENTITY_VALUE_TO_KEY_MAP[::OlaPoliciesTestHelper::PROBLEM] }
    expect(default_ola_scoper.inactive.where(where_clause).size.eql?(1)).to(eq(true))
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_PROBLEM))
    expect(ola_created_in_db_spec?).to(eq(true))
    expect(default_ola_scoper.active.where(where_clause).size.eql?(1)).to(eq(true))
  end
  it 'create ola policy with parent entity change should also activate deactivated default parent policy' do
    clean_default_olas_and_create_deactivated_default_ola(::OlaPoliciesTestHelper::CHANGE)
    where_clause = { parent_entity: ::OlaPoliciesTestHelper::PARENT_ENTITY_VALUE_TO_KEY_MAP[::OlaPoliciesTestHelper::CHANGE] }
    expect(default_ola_scoper.inactive.where(where_clause).size.eql?(1)).to(eq(true))
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_CHANGE))
    expect(ola_created_in_db_spec?).to(eq(true))
    expect(default_ola_scoper.active.where(where_clause).size.eql?(1)).to(eq(true))
  end
  it 'create ola policy with parent entity release should also activate deactivated default parent policy' do
    clean_default_olas_and_create_deactivated_default_ola(::OlaPoliciesTestHelper::RELEASE)
    where_clause = { parent_entity: ::OlaPoliciesTestHelper::PARENT_ENTITY_VALUE_TO_KEY_MAP[::OlaPoliciesTestHelper::RELEASE] }
    expect(default_ola_scoper.inactive.where(where_clause).size.eql?(1)).to(eq(true))
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_RELEASE))
    expect(ola_created_in_db_spec?).to(eq(true))
    expect(default_ola_scoper.active.where(where_clause).size.eql?(1)).to(eq(true))
  end
  it 'create ola policy with default policy having errors in save should rollback whole create operation' do
    default_ola, _custom_ola = setup_data_for_default_policy_error
    expect(Account.current.reload.ola_policies.size.eql?(2)).to(eq(true))
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_TICKET))
    assert_response(400)
    expect(Account.current.reload.ola_policies.size.eql?(2)).to(eq(true))
    expect(default_ola.reload.active).to be_falsey
  end
  it 'create should fail when olas feature is absent' do
    Account.current.features.customer_olas.delete
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_TICKET))
    assert_response(403)
    match_json(code: 'require_feature', message: 'The Customer Olas feature(s) is/are not supported in your plan. Please upgrade your account to use it.')
  end
  it 'create should fail when ola limit is over' do
    primary_ws = Workspace.primary_workspace.make_current
    stub_const('OlaPolicy::Constants::MAX_OLA_POLICY_PER_MODULE', ::OlaPoliciesTestHelper::MAX_LIMIT_PER_MODULE)
    (1..::OlaPoliciesTestHelper::MAX_LIMIT_PER_MODULE).each { create_ola_policy(workspace_id: primary_ws.display_id) }
    where_clause = { parent_entity: ::OlaPoliciesTestHelper::PARENT_ENTITY_VALUE_TO_KEY_MAP[::OlaPoliciesTestHelper::TICKET] }
    expect(Account.current.ola_policies.active.where(where_clause).size.eql?(::OlaPoliciesTestHelper::MAX_LIMIT_PER_MODULE)).to(eq(true))
    post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_TICKET))
    assert_response(400)
    expect(Account.current.reload.ola_policies.active.where(where_clause).size.eql?(::OlaPoliciesTestHelper::MAX_LIMIT_PER_MODULE)).to(eq(true))
  end
  it 'get condition fields for ticket' do
    params = controller_params[:params].merge(modules: ([::OlaPoliciesTestHelper::TICKET]))
    get(:filter_component_source_data, params: params)
    expect_field_data
  end
  it 'get condition fields for problem' do
    params = controller_params[:params].merge(modules: ([::OlaPoliciesTestHelper::PROBLEM]))
    get(:filter_component_source_data, params: params)
    expect_field_data
  end
  it 'get condition fields for change' do
    params = controller_params[:params].merge(modules: ([::OlaPoliciesTestHelper::CHANGE]))
    get(:filter_component_source_data, params: params)
    expect_field_data
  end
  it 'get condition fields for release' do
    params = controller_params[:params].merge(modules: ([::OlaPoliciesTestHelper::RELEASE]))
    get(:filter_component_source_data, params: params)
    expect_field_data
  end
  it 'update ticket task ola should work' do
    primary_ws = Workspace.primary_workspace.make_current
    ticket_task_ola = create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::TICKET), workspace_id: primary_ws.display_id)
    previous_name = ticket_task_ola.name
    updated_name = 'test new ticket ola name'
    put(:update, construct_params({ id: ticket_task_ola.id }, name: updated_name))
    response_hash = expect_and_get_response_hash
    expect(response_hash[:ola_policy][:name].eql?(updated_name)).to(eq(true))
    expect(ticket_task_ola.reload.name.eql?(previous_name)).to be_falsey
  end
  it 'update ticket task ola with same name should not work' do
    primary_ws = Workspace.primary_workspace.make_current
    name_to_be_classhed = 'name1'
    ola1 = create_ola_policy(name: name_to_be_classhed, workspace_id: primary_ws.display_id)
    expect(ola1.name).to(eq(name_to_be_classhed))
    ola2 = create_ola_policy(name: 'name another', workspace_id: primary_ws.display_id)
    put(:update, construct_params({ id: ola2.id }, name: name_to_be_classhed))
    assert_response(400)
  end
  it 'update problem task ola should work' do
    primary_ws = Workspace.primary_workspace.make_current
    problem_task_ola = create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::PROBLEM), workspace_id: primary_ws.display_id)
    previous_name = problem_task_ola.name
    updated_name = 'test new problem ola name'
    put(:update, construct_params({ id: problem_task_ola.id }, name: updated_name))
    response_hash = expect_and_get_response_hash
    expect(response_hash[:ola_policy][:name].eql?(updated_name)).to(eq(true))
    expect(problem_task_ola.reload.name.eql?(previous_name)).to be_falsey
  end
  it 'update change task ola should work' do
    primary_ws = Workspace.primary_workspace.make_current
    change_task_ola = create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::CHANGE), workspace_id: primary_ws.display_id)
    previous_name = change_task_ola.name
    updated_name = 'test new change ola name'
    put(:update, construct_params({ id: change_task_ola.id }, name: updated_name))
    response_hash = expect_and_get_response_hash
    expect(response_hash[:ola_policy][:name].eql?(updated_name)).to(eq(true))
    expect(change_task_ola.reload.name.eql?(previous_name)).to be_falsey
  end
  it 'update release task ola should work' do
    primary_ws = Workspace.primary_workspace.make_current
    release_task_ola = create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::RELEASE), workspace_id: primary_ws.display_id)
    previous_name = release_task_ola.name
    updated_name = 'test new release ola name'
    put(:update, construct_params({ id: release_task_ola.id }, name: updated_name))
    response_hash = expect_and_get_response_hash
    expect(response_hash[:ola_policy][:name].eql?(updated_name)).to(eq(true))
    expect(release_task_ola.reload.name.eql?(previous_name)).to be_falsey
  end
  it 'update ola with nil escalation should work' do
    primary_ws = Workspace.primary_workspace.make_current
    ola_policy = create_ola_policy(escalation: ({ resolution: ({ 1 => ({ time: 5400, agents_id: ([-3, -2, -1, 0]) }) }) }), workspace_id: primary_ws.display_id)
    expect(ola_policy.escalations).not_to be_empty
    put(:update, construct_params({ id: ola_policy.id }, escalation: nil))
    response_hash = expect_and_get_response_hash
    expect(response_hash[:ola_policy][:escalation].empty?).to(eq(true))
    expect(ola_policy.reload.escalations).to(be_empty)
  end
  it 'update ola with empty description should work' do
    primary_ws = Workspace.primary_workspace.make_current
    ola_policy = create_ola_policy(workspace_id: primary_ws.display_id)
    expect(ola_policy.description).not_to be_empty
    put(:update, construct_params({ id: ola_policy.id }, description: ''))
    response_hash = expect_and_get_response_hash
    expect(response_hash[:ola_policy][:description].eql?('')).to(eq(true))
    expect(ola_policy.reload.description).to(be_empty)
  end
  it 'activate rule bases ola should work' do
    primary_ws = Workspace.primary_workspace.make_current
    ola_policy = create_ola_policy(active: false, workspace_id: primary_ws.display_id)
    expect(ola_policy.active).to be_falsey
    put(:update, construct_params({ id: ola_policy.id }, active: true))
    expect_and_get_response_hash
    expect(ola_policy.reload.active).to be_truthy
  end
  it 'activate default ola should work' do
    primary_ws = Workspace.primary_workspace.make_current
    ola_policy = create_ola_policy(active: false, is_default: true, workspace_id: primary_ws.display_id)
    expect(ola_policy.active).to be_falsey
    put(:update, construct_params({ id: ola_policy.id }, active: true))
    expect_and_get_response_hash
    expect(ola_policy.reload.active).to be_truthy
  end
  it 'deactivate rule based ola should work' do
    primary_ws = Workspace.primary_workspace.make_current
    ola_policy = create_ola_policy(workspace_id: primary_ws.display_id)
    expect(ola_policy.active).to be_truthy
    put(:update, construct_params({ id: ola_policy.id }, active: false))
    expect_and_get_response_hash
    expect(ola_policy.reload.active).to be_falsey
  end
  it 'ticket deactivate default ola when ticket rule based ola are active should fail' do
    primary_ws = Workspace.primary_workspace.make_current
    ticket_default_ola_policy = create_ola_policy(is_default: true, parent_entity: (::OlaPoliciesTestHelper::TICKET), workspace_id: primary_ws.display_id)
    activated_custom_ola_policy = create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::TICKET), workspace_id: primary_ws.display_id)
    expect(activated_custom_ola_policy.active).to be_truthy
    expect(ticket_default_ola_policy.active).to be_truthy
    put(:update, construct_params({ id: ticket_default_ola_policy.id }, active: false))
    assert_response(400)
    expect(ticket_default_ola_policy.reload.active).to be_truthy
  end
  it 'problem deactivate default ola when problem rule based ola are active should fail' do
    primary_ws = Workspace.primary_workspace.make_current
    problem_default_ola_policy = create_ola_policy(is_default: true, parent_entity: (::OlaPoliciesTestHelper::PROBLEM), workspace_id: primary_ws.display_id)
    activated_custom_ola_policy = create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::PROBLEM), workspace_id: primary_ws.display_id)
    expect(activated_custom_ola_policy.active).to be_truthy
    expect(problem_default_ola_policy.active).to be_truthy
    put(:update, construct_params({ id: problem_default_ola_policy.id }, active: false))
    assert_response(400)
    expect(problem_default_ola_policy.reload.active).to be_truthy
  end
  it 'change deactivate default ola when change rule based ola are active should fail' do
    primary_ws = Workspace.primary_workspace.make_current
    change_default_ola_policy = create_ola_policy(is_default: true, parent_entity: (::OlaPoliciesTestHelper::CHANGE), workspace_id: primary_ws.display_id)
    activated_custom_ola_policy = create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::CHANGE), workspace_id: primary_ws.display_id)
    expect(activated_custom_ola_policy.active).to be_truthy
    expect(change_default_ola_policy.active).to be_truthy
    put(:update, construct_params({ id: change_default_ola_policy.id }, active: false))
    assert_response(400)
    expect(change_default_ola_policy.reload.active).to be_truthy
  end
  it 'release deactivate default ola when release rule based ola are active should fail' do
    primary_ws = Workspace.primary_workspace.make_current
    release_default_ola_policy = create_ola_policy(is_default: true, parent_entity: (::OlaPoliciesTestHelper::RELEASE), workspace_id: primary_ws.display_id)
    activated_custom_ola_policy = create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::RELEASE), workspace_id: primary_ws.display_id)
    expect(activated_custom_ola_policy.active).to be_truthy
    expect(release_default_ola_policy.active).to be_truthy
    put(:update, construct_params({ id: release_default_ola_policy.id }, active: false))
    assert_response(400)
    expect(release_default_ola_policy.reload.active).to be_truthy
  end
  it 'delete valid ola should work' do
    primary_ws = Workspace.primary_workspace.make_current
    ola_policy = create_ola_policy(workspace_id: primary_ws.display_id)
    expect(ola_policy.deleted).to be_falsey
    delete(:destroy, construct_params(id: ola_policy.id))
    assert_response(204)
    expect(ola_policy.reload.deleted).to be_truthy
  end
  it 'delete invalid ola should fail' do
    delete(:destroy, construct_params(id: Faker::Number.digit))
    assert_response(404)
  end
  it 'delete default ola should fail' do
    primary_ws = Workspace.primary_workspace.make_current
    default_ola = create_ola_policy(is_default: true, workspace_id: primary_ws.display_id)
    expect(default_ola.is_default).to be_truthy
    delete(:destroy, construct_params(id: default_ola.id))
    assert_response(405)
  end
  it 'delete bad ola should fail' do
    _default_ola, custom_ola = setup_data_for_default_policy_error
    delete(:destroy, construct_params(id: custom_ola.id))
    expect(response.status.eql?(200)).to be_falsey
  end
  it 'reorder api should reorder' do
    reordered_list_param, first_policy, second_policy, first_policy_past_position, second_policy_past_position = get_reorder_params
    Sidekiq::Testing.fake! do
      put(:reorder, construct_params(reordered_list_param))
    end
    enqueued_job = FreshPipe.jobs.select do |x|
      x['args'][0]['params']['class_name'].eql?('Helpdesk::OlaPolicy')
    end.last
    response_hash = expect_and_get_response_hash
    expect(response_hash[:ola_policies]).to_not(be_nil)
    assert_reorder_exact_positions(response_hash, first_policy, first_policy_past_position, second_policy, second_policy_past_position)
    expect(true).to(eq(enqueued_job['args'][0]['params']['central_changes']['model_changes'].key?('position')))
  end
  it 'reorder without reordered items param' do
    reordered_list_param, _first_policy, _second_policy, _first_policy_past_position, _second_policy_past_position = get_reorder_params
    reordered_list_param.delete(:reordered_items)
    put(:reorder, construct_params(reordered_list_param))
    assert_response(400)
  end
  it 'reorder heavy api should reorder multiple times' do
    ola_policies_array = prepare_ola_policies_in_db_for_reorder_test(1)
    ola_policies_ids = ola_policies_array.map(&:id).sort.map(&:to_s)
    reordered_list_param = get_reorder_heavy_shuffled_params(ola_policies_ids)
    put(:reorder, construct_params(reordered_list_param))
    expect_no_duplicate_positions_in_reorder_response
  end
  it 'update ola detail values should work' do
    primary_ws = Workspace.primary_workspace.make_current
    ola_policy = create_ola_policy(workspace_id: primary_ws.display_id)
    expect(ola_policy.ola_details.first.override_bhrs).to be_falsey
    expect(ola_policy.ola_details.first.escalation_enabled).to be_truthy
    put(:update, construct_params({ id: ola_policy.id }, ola_targets: ([{ escalation_enabled: false, business_hours: false, resolve_within: 7000, resolution_time_unit: 2 }])))
    expect_update_ola_details_response(ola_policy)
  end
  it 'update condition in ola default should ignore updating conditions' do
    primary_ws = Workspace.primary_workspace.make_current
    default_ola_policy = create_ola_policy(is_default: true, conditions: ({}), workspace_id: primary_ws.display_id)
    expect(default_ola_policy.is_default).to be_truthy
    expect({}).to(eq(default_ola_policy.conditions))
    conditions = { applicable_to: ({ all: ([{ evaluate_on: 'ticket', field_type: 'default_department', name: 'department_id', operator: 'is', value: 5 }]) }) }
    put(:update, construct_params({ id: default_ola_policy.id }, conditions))
    assert_response(200)
    expect({}).to(eq(default_ola_policy.reload.conditions))
  end
  it 'activate ola policy should also activate default policy' do
    default_ola = create_ola_policy(is_default: true, active: false)
    expect(default_ola.active).to be_falsey
    rule_based_ola = create_ola_policy(active: false)
    expect(rule_based_ola.is_default).to be_falsey
    put(:update, construct_params({ id: rule_based_ola.id }, active: true))
    expect(default_ola.reload.active).to be_truthy
  end
  it 'load meta data should work for ticket task ola' do
    department = get_department
    ticket_task_ola = create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::TICKET), conditions: department_conditions(::OlaPoliciesTestHelper::TICKET, department))
    params = controller_params
    get(:load_meta_data_for_ola, params: params[:params].merge(id: ticket_task_ola.id), format: :json)
    response_hash = expect_and_get_response_hash
    expect(response_hash).not_to be_empty
    expect(response_hash[:meta]).not_to be_empty
    expect({ department.id.to_s.to_sym => department.name }.eql?(response_hash[:meta][:department_id])).to(eq(true))
  end
  it 'create ola policy in global workspace' do
    begin
      (
      allow(@controller).to(receive(:check_privilege).and_return(true))
      primary_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      primary_ws.make_current
      post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_TICKET.merge!(workspace_id: primary_ws.display_id.to_i)))
      ola_created_in_db_spec?(primary_ws.display_id))
    ensure

    end
  end
  it 'name uniqueness ola policy in esm' do
    begin
      (
      allow(@controller).to(receive(:check_privilege).and_return(true))
      primary_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      primary_ws.make_current
      create_ola_policy(parent_entity: (::OlaPoliciesTestHelper::TICKET), name: @OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_TICKET['name'], workspace_id: primary_ws.display_id.to_i)
      post(:create, construct_params(@OLA_CREATE_PAYLOAD_WITH_PARENT_ENTITY_TICKET.merge!(workspace_id: primary_ws.display_id.to_i)))
      assert_response(400))
    ensure

    end
  end
  it 'index ola policies with esm' do
    begin
      (
      allow(@controller).to(receive(:check_privilege).and_return(true))
      local_ws = create_workspace(template_type: Workspace::TEMPLATE_TYPE[:hr], display_id: 2)
      create_ola_policy(workspace_id: local_ws.display_id)
      get(:index, params: controller_params[:params].merge!(workspace_id: local_ws.display_id))
      assert_response(200)
      match_json(ola_policies_index_pattern(Workspace.current.ola_policies.all_policies)))
    ensure

    end
  end
  it 'index ola policies with essentials plan should show only ticket parent entity policies' do
    begin
      allow_any_instance_of(Account).to(receive(:esm_cloud_type?).and_return(true))
      allow(@controller).to(receive(:check_privilege).and_return(true))
      primary_ws = Workspace.primary_workspace
      create_ola_policy({workspace_id: primary_ws.display_id, parent_entity: ::OlaPoliciesTestHelper::PARENT_ENTITY_VALUE_TO_KEY_MAP[::OlaPoliciesTestHelper::TICKET]})
      create_ola_policy({workspace_id: primary_ws.display_id, parent_entity: ::OlaPoliciesTestHelper::PARENT_ENTITY_VALUE_TO_KEY_MAP[::OlaPoliciesTestHelper::PROBLEM]})
      create_ola_policy({workspace_id: primary_ws.display_id, parent_entity: ::OlaPoliciesTestHelper::PARENT_ENTITY_VALUE_TO_KEY_MAP[::OlaPoliciesTestHelper::CHANGE]})
      create_ola_policy({workspace_id: primary_ws.display_id, parent_entity: ::OlaPoliciesTestHelper::PARENT_ENTITY_VALUE_TO_KEY_MAP[::OlaPoliciesTestHelper::RELEASE]})
      get(:index, params: controller_params[:params].merge!(workspace_id: primary_ws.display_id))
      parsed_response = JSON.parse(response.body)
      pcr_ola_policies = parsed_response['ola_policies'].select { |ola_policy| ola_policy['parent_entity'] != 'ticket' }
      assert_response(200)
      expect(pcr_ola_policies).to be_empty
    ensure

    end
  end

  describe 'Translation use case' do

    before_all do
      task_form_setup
      Account.current.features.custom_translations.create
    end

    it 'task field choice hash method should return translated value' do
      choice_data = [{ id: '1', position: 1, value: 'custom dropdown field english choice 1' }, { id: '2', position: 2, value: 'custom dropdown field english choice 1' }]
      create_custom_field(:dropdown, { column_name: 'cf_number01', label_value: 'custom dropdown field', choices: choice_data})
      allow(CustomTranslate).to(receive(:label)).and_wrap_original do |_method, label_value|
        custom_translation_label[label_value] || label_value
      end
      custom_dropdown_field = form.fields.find { |f| f.label == 'custom dropdown field' }
      res = custom_dropdown_field.choices_hash(true)
      choice_data.each do |ch|
        expect(custom_translation_label[ch[:value]].in?(res.values)).to(be(true))
      end
    end

    it 'task field choice hash method should not  translated value if t_flag is not passed' do
      choice_data = [{ id: '1', position: 1, value: 'custom dropdown field english choice 1' }, { id: '2', position: 2, value: 'custom dropdown field english choice 1' }]
      create_custom_field(:dropdown, { column_name: 'cf_number01', label_value: 'custom dropdown field', choices: choice_data})
      allow(CustomTranslate).to(receive(:label)).and_wrap_original do |_method, label_value|
        custom_translation_label[label_value] || label_value
      end
      custom_dropdown_field = form.fields.find { |f| f.label == 'custom dropdown field' }
      res = custom_dropdown_field.choices_hash
      choice_data.each do |ch|
        expect(ch[:value].in?(res.values)).to(be(true))
      end
    end

  end

  context '#MSP filter_component_source_data' , account_mode: :msp do
    include WorkspaceFormHelper
    include TicketHelper

    let(:workspace) { Account.current.workspaces.primary_workspace }

    before_all do
      @account = Account.fetch_by_id(@account.id)
      @account.make_current
      create_workspace_form(build_sample_custom_fields)
      create_multiple_contact_fields
      create_custom_text_field(options: { name: 'custom_text_1', workspace_id: Account.current.workspaces.primary_workspace.display_id })
    end

    before(:each) do
      log_in(@agent)
    end

    it 'should return filter component source data for ticket and requester module' do
      get :filter_component_source_data, params: construct_params({ modules: ['ticket'] })[:params].merge(workspace_id: workspace.display_id)
      expect(response).to have_http_status(:ok)
      resp = JSON.parse(response.body)
      expected_names = %w[ticket ticket_task_form requester]
      actual_names = resp.map { |r| r['name'] }
      expect(actual_names).to match_array(expected_names)
      requester_fields = resp[2]['choices']
      requester_field_names = requester_fields.map { |field| field['name'] }
      requester_field_list = BusinessRules::Constants::MSP_CONTACT_FIELDS + %w[custom_text_1 custom_dropdown_1 custom_checkbox_1]
      requester_field_list.each do |f_name|
        expect(requester_field_names).to include(f_name)
      end
    end

    it 'should return filter component source data for ticket and requester module in global workspace' do
      allow_any_instance_of(Workspace).to(receive(:global_workspace?).and_return(true))
      get :filter_component_source_data, params: construct_params({ modules: ['ticket'] })[:params].merge(workspace_id: workspace.display_id)
      expect(response).to have_http_status(:ok)
      resp = JSON.parse(response.body)
      expected_names = %w[ticket ticket_task_form requester workspace]
      actual_names = resp.map { |r| r['name'] }
      expect(actual_names).to match_array(expected_names)
      requester_fields = resp[2]['choices']
      requester_field_names = requester_fields.map { |field| field['name'] }
      requester_field_list = BusinessRules::Constants::MSP_CONTACT_FIELDS + %w[custom_text_1 custom_dropdown_1 custom_checkbox_1]
      requester_field_list.each do |f_name|
        expect(requester_field_names).to include(f_name)
      end
      workspace_data = resp.find { |r| r['name'] == 'workspace' }
      workspace_field_names = workspace_data['choices'].map { |field| field['name'] }
      expect(workspace_field_names).to include('custom_checkbox', 'custom_number', 'custom_dropdown', 'email_domain')
    end

    it 'should return filter component source data for ticket and requester module' do
      Account.current.features.msp_plugin.create
      get :filter_component_source_data, params: construct_params({ modules: ['ticket'] })[:params].merge(workspace_id: workspace.display_id)
      expect(response).to have_http_status(:ok)
      resp = JSON.parse(response.body)
      expected_names = %w[ticket ticket_task_form requester]
      actual_names = resp.map { |r| r['name'] }
      expect(actual_names).to match_array(expected_names)
      Account.current.features.msp_plugin.destroy
    end
  end

  private

  def wrap_cname(params)
    { @controller.send('nscname') => params }
  end

  def module_name
    @mod_name ||= 'ticket'
  end

  def custom_translation_label
    translation_data = {
      'custom text field english' => 'custom text field french',
      'custom dropdown field english' => 'custom dropdown field french',
      'custom dropdown field english choice 1' => 'custom dropdown field english choice 1 french',
      'custom dropdown field english choice 2' => 'custom dropdown field english choice 2 french',
      'custom nested field parent level 1' => 'custom nested field parent level 1 french',
      'custom nested field sub child level 2' => 'custom nested field sub child level 2 french',
      'custom nested field item level 3' => 'custom nested field item level 3 french',
      'Level 1 parent item english' => 'Level 1 parent item french',
      'Level 2 child item english' => 'Level 2 child item french',
      'Level 3 sub child item english' => 'Level 3 sub child item french',
      'Hardware' => 'Hardware french',
      'Computer' => 'Computer french'
    }.freeze
    translation_data
  end
end
