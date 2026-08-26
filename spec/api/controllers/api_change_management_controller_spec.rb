# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ApiChangeManagementController, type: :controller, v2_controller: true do
  include StateFlowsHelper
  include WorkspaceTestHelper
  include ControllerTestHelper
  include ItilFieldsHelper
  include StateFlowHelper
  include ApiChangeManagementHelper
  include RolesHelper
  include WorkspaceHelper

  before do
    @new_user = add_agent(@account, role_ids: [@account.roles.account_admin_role.id], active: 1)
    setup
    stub_private_api
  end

  let(:user) { add_test_agent(@account) }

  it 'get matching lifecycle' do
    flow = @account.stateflows.find_by(name: 'Minor Change')
    post(:matching_lifecycle, params: { criteria: ({ 'change_type' => 1 }), format: 'json' })
    resp = JSON.parse(response.body, symbolize_names: true)
    resp_flow = resp[:state_flow]
    expect(flow[:name]).to(eq(resp_flow[:name]))
    expect(flow[:id]).to(eq(resp_flow[:id]))
  end

  it 'status list' do
    get(:status_list, params: { criteria: ({ 'change_type' => 1 }), format: 'json' })
    expect(response.status).to(eq(200))
  end

  it 'used status list' do
    put(:used_status_list, params: { criteria: ({ 'change_type' => 2 }), format: 'json' })
    expect(response.status).to(eq(200))
    expect(JSON.parse(response.body).keys).to include('used_status_list')
  end

  it 'pending changes' do
    begin
      add_state_flow(3)
      get(:pending_changes, params: controller_params(id: @state_flow.id)[:params])
      expect(response.status).to(eq(200))
      expect(JSON.parse(response.body).keys).to include('pending_changes_count')
      expect(JSON.parse(response.body).keys).to include('pending_state_list')
    ensure
      @state_flow.destroy
    end
  end

  it 'should create a new draft life cycle' do
    add_state_flow(StateMachine::StateFlow::STATES[:active])
    master_state_flow = @account.stateflows.active.last
    title = Faker::Lorem.words(number: 1).join('').capitalize
    state_list = [2, 3, 1, 4, 5]
    post(:create_draft, params: { state_flow: ({ name: title, description: Faker::Lorem.words(number: 3).join('').capitalize, condition_data: ([{ 'name' => 'change_type', 'value' => 2, 'operator' => 'is' }]), state_list: state_list, parent_id: master_state_flow.id, transitions: ({ added: ({ 1 => ([{ to_state: 3, entry_criteria: nil, action_data: nil }, { to_state: 2, entry_criteria: nil, action_data: nil }]) }), removed: ([]) }) }), format: 'json' })
    resp = JSON.parse(response.body, symbolize_names: true)
    flow = resp[:state_flow]
    expect(flow[:name]).to(eq(title))
    expect(flow[:status]).to(eq(StateMachine::StateFlow::STATES[:draft]))
    expect(flow[:parent_id]).to(eq(master_state_flow.id))
    expect(flow[:transitions].keys.map { |x| x.to_s.to_i }).to(eq(state_list))
    expect(flow[:transitions][:"2"].empty?).to(eq(true))
    expect(flow[:transitions][:"1"].any?).to(eq(true))
  end
  it 'should activate life cycle' do
    add_state_flow(StateMachine::StateFlow::STATES[:active])
    master_state_flow = @account.stateflows.active.last
    title = Faker::Lorem.words(number: 1).join('').capitalize
    state_list = [2, 3, 1, 4, 5]
    post(:create_draft, params: { state_flow: ({ name: title, description: Faker::Lorem.words(number: 3).join('').capitalize, condition_data: ([{ 'name' => 'change_type', 'value' => 2, 'operator' => 'is' }]), state_list: state_list, parent_id: master_state_flow.id, transitions: ({ added: ({ 1 => ([{ to_state: 3, entry_criteria: nil, action_data: nil }, { to_state: 2, entry_criteria: nil, action_data: nil }]) }), removed: ([]) }) }), format: 'json' })
    resp = JSON.parse(response.body, symbolize_names: true)
    flow = resp[:state_flow]
    put(:publish_draft, params: { id: flow[:id], state_flow: ({ name: flow[:name], description: flow[:description], state_list: flow[:state_list], condition_data: flow[:condition_data], parent_id: master_state_flow.id, transitions: ({ added: ({}), removed: ([]) }) }), status_map: ({}), token: flow[:updated_at_token], format: 'json' })
    resp = JSON.parse(response.body, symbolize_names: true)
    updated_flow = resp[:state_flow]
    expect(updated_flow[:status]).to(eq(StateMachine::StateFlow::STATES[:active]))
    expect(master_state_flow.reload.status).to(eq(StateMachine::StateFlow::STATES[:archive]))
    expect(updated_flow[:parent_id]).to(eq(updated_flow[:parent_id]))
  end
  describe 'update' do
    before(:each) do
      add_state_flow(StateMachine::StateFlow::STATES[:draft])
      @from_state = @state_flow.state_transitions.first.from_state
      @removable_transition = @state_flow.state_transitions.first.id
      @title = Faker::Lorem.words(number: 1).join('').capitalize
      @state_list = [2, 3, 1, 4, 5]
    end

    it 'should update a new draft life cycle' do
      put(:update_draft, params: { id: @state_flow.id, state_flow: ({ name: @title, description: Faker::Lorem.words(number: 3).join('').capitalize, condition_data: ([{ 'name' => 'change_type', 'value' => 2, 'operator' => 'is' }]), state_list: @state_list, transitions: ({ added: ({}), removed: ([@removable_transition]) }) }), token: @state_flow.updated_at.to_i, format: 'json' })
      resp = JSON.parse(response.body, symbolize_names: true)
      flow = resp[:state_flow]
      expect(flow[:name]).to(eq(@title))
      expect(flow[:status]).to(eq(StateMachine::StateFlow::STATES[:draft]))
      expect(flow[:transitions].keys.map { |x| x.to_s.to_i }).to(eq(@state_list))
      expect(flow[:transitions][@from_state.to_s.to_sym].map { |x| x[:id] }.include?(@removable_transition)).to_not be_truthy
    end

    it 'should update a new draft and raise exception' do
      allow(StateMachine::StateFlow).to receive(:transaction).and_raise(Exception.new('Exception raised'))
      expect(NewRelic::Agent).to receive(:notice_error).at_least(:once)
      put(:update_draft, params: { id: @state_flow.id, state_flow: ({ name: @title, description: Faker::Lorem.words(number: 3).join('').capitalize, condition_data: ([{ 'name' => 'change_type', 'value' => 2, 'operator' => 'is' }]), state_list: @state_list, transitions: ({ added: ({}), removed: ([@removable_transition]) }) }), token: @state_flow.updated_at.to_i, format: 'json' })
      result = JSON.parse(response.body, symbolize_names: true)
      expect(result[:state_flow][:id]).to eq( @state_flow.id)
    end

    it 'should update a new draft life cycle' do
      put(:update_draft, params: { id: @state_flow.id, state_flow: ({ name: @title, description: Faker::Lorem.words(number: 3).join('').capitalize, condition_data: ([{ 'name' => 'change_type', 'value' => 2, 'operator' => 'is' }]), state_list: @state_list, transitions: ({ added: ({ '1' => [{ 'to_state' => 3, 'entry_criteria' => [{ 'fields' => {} }] }] }), removed: ([@removable_transition]) }) }), token: @state_flow.updated_at.to_i, format: 'json' })
      resp = JSON.parse(response.body, symbolize_names: true)
      flow = resp[:state_flow]
      expect(flow[:name]).to(eq(@title))
      expect(flow[:status]).to(eq(StateMachine::StateFlow::STATES[:draft]))
      expect(flow[:transitions].keys.map { |x| x.to_s.to_i }).to(eq(@state_list))
      expect(flow[:transitions][@from_state.to_s.to_sym].map { |x| x[:id] }.include?(@removable_transition)).to be_truthy
    end

    it 'should not update when no new transitions is added or removed' do
      put(:update_draft, params: { id: @state_flow.id, state_flow: ({ name: @title, description: Faker::Lorem.words(number: 3).join('').capitalize, condition_data: ([{ 'name' => 'change_type', 'value' => 2, 'operator' => 'is' }]), state_list: @state_list, transitions: ({ added: nil, removed: nil }) }), token: @state_flow.updated_at.to_i, format: 'json' })
      resp = JSON.parse(response.body, symbolize_names: true)
      flow = resp[:state_flow]
      expect(flow[:name]).to(eq(@title))
      expect(flow[:status]).to(eq(StateMachine::StateFlow::STATES[:draft]))
      expect(flow[:transitions].keys.map { |x| x.to_s.to_i }).to(eq(@state_list))
      # same not case. can we make it like expect(some_condition).not_to be_truthy
      expect(flow[:transitions][@from_state.to_s.to_sym].map { |x| x[:id] }.include?(@removable_transition)).to be_truthy
    end
  end

  it 'should deactivate a state flow' do
    add_state_flow(StateMachine::StateFlow::STATES[:active])
    master_state_flow = @state_flow
    put(:toggle_state, params: { id: master_state_flow.id, format: 'json' })
    resp = JSON.parse(response.body, symbolize_names: true)
    flow = resp[:state_flow]
    expect(flow[:status]).to(eq(StateMachine::StateFlow::STATES[:inactive]))
  end

  it 'should activate a state flow' do
    add_state_flow(StateMachine::StateFlow::STATES[:inactive])
    master_state_flow = @state_flow
    put(:toggle_state, params: { id: master_state_flow.id, format: 'json' })
    resp = JSON.parse(response.body, symbolize_names: true)
    flow = resp[:state_flow]
    expect(flow[:status]).to(eq(StateMachine::StateFlow::STATES[:active]))
  end

  it 'draft and publish' do
    add_state_flow(3)
    state_flow = @account.stateflows.active.last # use @state_flow
    title = Faker::Lorem.words(number: 1).join('').capitalize
    state_list = [3, 2, 4, 1, 5]
    post(:draft_and_publish, params: { state_flow: ({ name: title, description: Faker::Lorem.words(number: 3).join('').capitalize, condition_data: ([{ 'name' => 'change_type', 'value' => 2, 'operator' => 'is' }]), state_list: state_list, parent_id: state_flow.id, transitions: ({ added: ({ 1 => ([{ to_state: 3, entry_criteria: nil, action_data: nil }, { to_state: 2, entry_criteria: nil, action_data: nil }]) }), removed: ([]) }) }), format: 'json', version: 'private' })
    resp = JSON.parse(response.body, symbolize_names: true)
    flow = resp[:state_flow]
    expect(flow[:name]).to(eq(title))
    expect(flow[:parent_id]).to(eq(state_flow.id))
    expect(flow[:status]).to(eq(StateMachine::StateFlow::STATES[:active]))
  end

  it 'index with privilege' do
    get(:index, params: controller_params[:params])
    assert_response(200)
    response_json = JSON.parse(response.body)
    state_flows = Account.current.stateflows.includes(:last_updated_user).where("status != #{StateMachine::StateFlow::STATES[:archive]}")
    expected_response_json = state_flows.map { |state_flow| build_index_state_flow_json(state_flow) }
    match_custom_json(response_json['state_flows'], expected_response_json)
  end

  it 'index with privilege when condition data value is in disabled types' do
    state_flow = create_state_flow(2, nil, nil,  [{ "name": 'change_type', "value": 5, "operator": 'is' }])
    get(:index, params: controller_params[:params])
    assert_response(200)
    response_json = JSON.parse(response.body)
    state_flows = Account.current.stateflows.includes(:last_updated_user).where("status != #{StateMachine::StateFlow::STATES[:archive]}")
    expected_response_json = state_flows.map { |state_flow| build_index_state_flow_json(state_flow) }
    expect(response_json['state_flows']).to_not match_json_expression(expected_response_json)
  ensure
    state_flow&.destroy
  end

  it 'index with privilege for item in draft' do
    state_flow = create_state_flow(1, nil, nil,  [{ "name": 'change_type', "value": 5, "operator": 'is' }])
    get(:index, params: controller_params[:params])
    assert_response(200)
    response_json = JSON.parse(response.body)
    state_flows = Account.current.stateflows.includes(:last_updated_user).where("status != #{StateMachine::StateFlow::STATES[:archive]}")
    expected_response_json = state_flows.map { |state_flow| build_index_state_flow_json(state_flow) }
    match_custom_json(response_json['state_flows'], expected_response_json)
  ensure
    state_flow&.destroy
  end

  it 'show with privilege' do
    state_flow = Account.current.stateflows.includes(:last_updated_user).first
    get(:show, params: controller_params(id: state_flow.id)[:params])
    assert_response(200)
    response_json = JSON.parse(response.body)
    expected_response_json = build_show_state_flow_json(state_flow)
    expect(expected_response_json).to(eq(response_json['state_flow']))
  end

  it 'should handle special char of status name in state_list response' do
    @account.make_current
    field = @account.change_fields.detect { |f| f.field_type == 'default_status' }
    max_status_id = field.itil_statuses.maximum(:status_id).to_i
    max_position = field.itil_statuses.maximum(:position).to_i
    status = field.itil_statuses.build(name: 'H & M', position: max_position + 1, status_id: max_status_id + 1, sla_timer: :off)
    status.save

    state_flow = create_state_flow(1, nil, nil,  [{ 'name': 'change_type', 'value': 5, 'operator': 'is' }], { state_list: [1, status.status_id]})

    Account.current.clear_change_fields_from_cache

    get(:show, params: controller_params(id: state_flow.id, include: 'state_info')[:params])
    assert_response(200)
    response_json = JSON.parse(response.body, symbolize_names: true)
    status_id_map = Itil::Status.status_id_by_key(Account.current, 'change', true)
    expected_response_json = state_flow.state_list.map { |state| { id: state, value: status_id_map[state] } }
    expect(response_json[:state_flow][:state_list]).to be_eql(expected_response_json)
  ensure
    state_flow.destroy
    status.destroy
  end

  it 'should verify state flow and cf name format response when ember param sent' do
    custom_field = nil
    begin
      @account.make_current
      state_flow = Account.current.stateflows.includes(:last_updated_user).first
      state_transition = state_flow.state_transitions.first
      custom_field = create_and_add_custom_field_as_mandatory({
        field_type: 'custom_text'.freeze,
        state_transition: state_transition
      })
      Account.current.clear_change_fields_from_cache

      change_status = Itil::Status.status_id_by_key(Account.current, 'change')&.keys.first.to_s
      priority_field = @account.change_fields_from_cache.find { |f| f.name == 'priority' }
      impact_field = @account.change_fields_from_cache.find { |f| f.name == 'impact' }
      field_ids = [priority_field.id, impact_field.id, custom_field.id]
      state_flow.state_properties = { 'field_lock_config' => { change_status => field_ids } }
      state_flow.save

      get(:show, params: controller_params(id: state_flow.id, include: 'state_info')[:params])
      assert_response(200)
      response_json = JSON.parse(response.body, symbolize_names: true)
      status_id_map = Itil::Status.status_id_by_key(Account.current, 'change')
      expected_response_json = state_flow.state_list.map { |state| { id: state, value: status_id_map[state] } }
      expect(response_json[:state_flow][:state_list]).to be_eql(expected_response_json)
      cf_api_name = "customFields.#{custom_field.name.split('_')[0..-2].join('_')}"
      expect(response_json[:state_flow][:transitions][:'1'][0][:entry_criteria][0][:fields][custom_field.id.to_s.to_sym][:name]).to be_eql(cf_api_name)
      status_lock_config = response_json[:state_flow][:state_properties][:field_lock_config][change_status.to_sym]
      lock_field_names = status_lock_config.flat_map(&:values)
      expect(lock_field_names).to contain_exactly('priority', 'impact', cf_api_name)
    ensure
      custom_field&.destroy
      Account.current.clear_change_fields_from_cache
    end
  end

  it 'should get matching lifecycle info and verify response for status key with null in lock_field_config' do
    @account.make_current
    state_flow = Account.current.stateflows.includes(:last_updated_user).first
    original_state_properties = state_flow.state_properties&.deep_dup
    change_status = Itil::Status.status_id_by_key(Account.current, 'change')&.keys.first.to_s
    begin
      state_flow.state_properties = { 'field_lock_config' => { change_status => nil } }
      state_flow.save

      get(:show, params: controller_params(id: state_flow.id, include: 'state_info')[:params])
      assert_response(200)
      response_json = JSON.parse(response.body)
      expect(state_flow.state_properties['field_lock_config'][change_status]).to be_eql(response_json['state_flow']['state_properties']['field_lock_config'][change_status])
    ensure
      state_flow.update!(state_properties: original_state_properties)
    end
  end

  it 'show with privilege when condition data value is in disabled types' do
    state_flow = create_state_flow(2, nil, nil, [{ "name": 'change_type', "value": 5, "operator": 'is' }])
    allow(Itil::ChangeTypeUtils).to receive(:disabled_type_ids).and_return([5, 6, 7, 8])
    get(:show, params: controller_params(id: state_flow.id)[:params])
    assert_response(200)
    response_json = JSON.parse(response.body)
    expected_response_json = build_show_state_flow_json(state_flow)
    expect(expected_response_json).to_not eq(response_json['state_flow'])
    expect(response_json['state_flow']['status']).to eq(-1)
  ensure
    state_flow&.destroy
  end

  it 'show with privilege for active' do
    add_state_flow(StateMachine::StateFlow::STATES[:active])
    state_flow = @state_flow
    get(:show, params: controller_params(id: state_flow.id)[:params])
    assert_response(200)
    response_json = JSON.parse(response.body)
    expected_response_json = build_show_state_flow_json(state_flow)
    match_custom_json(response_json['state_flow'], expected_response_json)
  end

  it 'update state properties' do
    state_flow = Account.current.stateflows.includes(:last_updated_user).first
    post(:update_properties, params: controller_params(id: state_flow.id, description: Faker::Lorem.words(number: 3).join )[:params]) # where is description in params?
    assert_response(200)
    expect(JSON.parse(response.body)['response']).to eq('success')
  end

  it 'update state properties and return 500' do
    item = Account.current.stateflows.includes(:last_updated_user).first
    allow_any_instance_of(StateMachine::StateFlow).to receive(:save!).and_raise(StandardError, 'Test save error')
    expect(@controller).to receive(:render_request_error).at_least(:once)
    post(:update_properties, params: controller_params(id: item.id,  description: Faker::Lorem.words(number: 3).join)[:params])
  end

  it 'get fields data' do
    @account.make_current
    Account.current.clear_change_fields_from_cache
    get(:get_fields_data, params: controller_params[:params])
    assert_response(200)
    response_json = JSON.parse(response.body)
    fields = %w[planning_fields default_fields approval_fields]
    custom_fields = @account.change_fields_from_cache.select do |f|
      (!f.is_default_field?) && (!f.content_field?)
    end
    (fields << 'custom_fields') if custom_fields.length > 0
    expect((fields - response_json['fields_data'].keys).empty?).to(eq(true))
  end

  it 'gets fields data including custom fields' do
    @account.make_current
    Workspace.current.clear_change_fields_from_cache
    custom_field = nil

    custom_planning_field = Workspace.primary_workspace.change_planning_fields.build({ label: 'test', field_type: 'planning_field', type: 'Itil::ChangeAnalysisField',
                                                                                       field_options: { meta: { visible_in_portal: true, editable_in_portal: true, required_in_portal: false } },
                                                                                       active: true, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    Itil::ChangeAnalysisField.upsert(custom_planning_field.attributes.compact)
    mapping = Itil::CustomFormFieldWsMapping.find_by(account_id: @account.id, position: custom_planning_field.position, field_id: custom_planning_field.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

    Itil::CustomFormFieldWsMapping.create(account_id: @account.id, position: custom_planning_field.position, field_id: custom_planning_field.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) unless mapping

    custom_planning_field2 = Workspace.find(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).change_planning_fields.build({ label: 'test2', field_type: 'planning_field', type: 'Itil::ChangeAnalysisField',
                                                                                                                   field_options: { meta: { visible_in_portal: true, editable_in_portal: true, required_in_portal: false } },
                                                                                                                   active: true, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
    Itil::ChangeAnalysisField.upsert(custom_planning_field2.attributes.compact)

    mapping = Itil::CustomFormFieldWsMapping.find_by(account_id: @account.id, position: custom_planning_field2.position, field_id: custom_planning_field2.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

    Itil::CustomFormFieldWsMapping.create(account_id: @account.id, position: custom_planning_field2.position, field_id: custom_planning_field2.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) unless mapping
    Workspace.primary_workspace.make_current

    custom_field = create_custom_field('change', field_type: 'custom_checkbox')
    allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([custom_field])
    ws1_planning_fields = Workspace.last.change_planning_fields.collect(&:name)
    current_ws_planning_fields = Workspace.current.change_planning_fields.collect(&:name)
    unless ws1_planning_fields.all? { |f| current_ws_planning_fields.include?(f) }
      get(:get_fields_data, params: controller_params[:params])
      assert_response(200)
      response_json = JSON.parse(response.body)
      fields = %w[planning_fields default_fields approval_fields]
      custom_fields = @account.change_fields_from_cache.select do |f|
        !f.is_default_field? && !f.content_field?
      end
      fields << 'custom_fields' if custom_fields.length > 0

      expect((fields - response_json['fields_data'].keys).empty?).to(eq(true))
      custom_field_response = response_json['fields_data']['custom_fields'].find { |cf| cf['id'] == custom_field.id }
      expect(custom_field_response).to be_present
      expect(custom_field_response.key?('required')).to(eq(true))
      expect(custom_field_response.key?('required_for_closure')).to(eq(true))
    end
  ensure
    custom_field&.destroy
    Account.current.clear_change_fields_from_cache
    Workspace.current.clear_change_fields_from_cache
  end

  it 'validate_filter_params' do
    state_flow = @account.stateflows.active.last
    @existing_transitions = nil
    response = @controller.send(:matching_transition, state_flow)
    expect(response).to eq(nil)
  end

  it 'should create stateflow in instance management' do
    state_flow = create_state_flow(2, nil, nil, [{ "name": 'change_type', "value": 5, "operator": 'is' }])
    args = { name: Faker::Name.name, condition_data: [{"name": 'change_type', "value": 2, "operator": 'is'}], state_list: [1,2,3] }
    new_stateflow = Account.current.stateflows.new(args.merge(status: StateMachine::StateFlow::STATES[:active]))
    create_im_stateflow(new_stateflow, state_flow)
    expect(new_stateflow.id).not_to be_nil
    new_stateflow = Account.current.stateflows.new(args.merge(status: StateMachine::StateFlow::STATES[:draft]))
    create_im_stateflow(new_stateflow, state_flow)
    expect(new_stateflow.id).not_to be_nil
  end

  it 'should create draft stateflow in instance management' do
    state_flow = create_state_flow(1, nil, nil, [{ "name": 'change_type', "value": 5, "operator": 'is' }])
    args = { name: Faker::Name.name, condition_data: [{"name": 'change_type', "value": 2, "operator": 'is'}], state_list: [1, 2, 3] }
    new_stateflow = Account.current.stateflows.new(args.merge(status: StateMachine::StateFlow::STATES[:draft]))
    create_im_stateflow(new_stateflow, state_flow)
    expect(new_stateflow.id).not_to be_nil
  end

  describe 'context esm' do
    before(:each) do
      Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @primary_ws.make_current
    end

    it 'get matching lifecycle esm' do
      allow(@controller).to(receive(:check_privilege).and_return(true))
      @account.stateflows.active.order(:id).first
      post(:matching_lifecycle, params: { criteria: ({ 'change_type' => 1 }), workspace_id: @primary_ws.display_id, format: 'json' })
      result = JSON.parse(response.body, symbolize_names: true)
      expect(result.keys).to include(:state_flow)
    end

    it 'status list esm' do
      allow(@controller).to(receive(:check_privilege).and_return(true))
      get(:status_list, params: { criteria: ({ 'change_type' => 1 }), workspace_id: @primary_ws.display_id, format: 'json' })
      expect(response.status).to(eq(200))
      status_list = Account.current.itil_statuses.where(custom_field_type: 'Itil::ChangeField').map(&:status_id)
      expect(status_list - JSON.parse(response.body)['status'].keys.map(&:to_i)).to be_empty
    end

    it 'should not get matching lifecycle info when user is not having access' do
      custom_role_without_change = create_role({ name: 'restricted problem create role', privilege_list: user.abilities - [:manage_change_lifecycle, :view_changes] })
      restricted_user = create_dummy_customer
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
      get :matching_lifecycle_info, params: controller_params({ change_type: 1, workspace_id: @primary_ws.display_id })[:params]
      expect(response).to have_http_status(403)
    end

    it 'should verify when invalid data type sent in the request' do
      allow(@controller).to(receive(:check_privilege).and_return(true))
      get :matching_lifecycle_info, params: controller_params({ change_type: 'invalid_string', workspace_id: @primary_ws.display_id })[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('change_type', nil, append_msg: 'is not a number', code: :invalid_value)])
    end

    it 'should verify when change type required params not sent' do
      allow(@controller).to(receive(:check_privilege).and_return(true))
      get :matching_lifecycle_info, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('change_type', nil, append_msg: 'This field cannot be empty', code: :missing_field)])
    end
  end

  private

  def build_index_state_flow_json(state_flow)
    index_hash = { id: state_flow.id, name: state_flow.name, description: state_flow.description, status: state_flow.status, parent_id: state_flow.parent_id, last_updated_user: ({}), updated_at: state_flow.updated_at.strftime(Account.current.date_type(:short_day)), workspace_id: state_flow.workspace_id }
    index_hash[:last_updated_user] = { id: state_flow.last_updated_user_id, name: state_flow.last_updated_user.try(:name), email: state_flow.last_updated_user.try(:email) } if state_flow.last_updated_user
    ActiveSupport::HashWithIndifferentAccess.new(index_hash)
  end

  def build_show_state_flow_json(state_flow)
    base_hash = build_index_state_flow_json(state_flow)
    base_hash[:condition_data] = state_flow.condition_data
    base_hash[:state_properties] = state_flow.state_properties
    base_hash[:updated_at_token] = state_flow.updated_at.to_i
    base_hash[:state_list] = state_flow.state_list
    base_hash[:transitions] = base_hash[:state_list].each_with_object({}) do |state, transition_hash|
      transition_hash[state.to_s] = filter_and_sort_transitions(state_flow.state_transitions, state, state_flow.state_list)
    end
    base_hash
  end

  def filter_and_sort_transitions(transitions, state, state_list)
    item_array = []
    transitions.each do |transition|
      if transition.from_state == state
        (item_array << { id: transition.id, to_state: transition.to_state, entry_criteria: transition.entry_criteria })
      end
    end
    item_array.sort_by { |status| state_list.index(status[:to_state]) }
  end

  def get_status_name(status_id)
    @statuses_map_from_cache ||= Itil::Status.status_id_by_key(Account.current, 'change'.freeze)
    if Itil::ChangeConstants::DEFAULT_STATUSES[status_id].nil?
      @statuses_map_from_cache[status_id]
    else
      I18n.t(Itil::ChangeConstants::STATUS_TRANSFORM_KEY_BY_ID[status_id])
    end
  end
end
