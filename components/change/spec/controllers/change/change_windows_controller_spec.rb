# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Change::ChangeWindowsController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }
  include ActiveSupport::Testing::TimeHelpers
  include(Change::ChangeWindowsTestHelper)
  include(Itil::ChangeHelper)
  include(ItilFieldsHelper)
  include(GroupsTestHelper)
  include Cmdb::CmdbTestHelper
  include RolesHelper
  include ControllerTestHelper
  include AccountHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include Itil::BoLegoHelper

  before { setup }
  def wrap_cname(params)
    { :change_window => params }
  end
  def change_params
    subject = Faker::Lorem.words(number: 10).join(" ")
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    @create_group ||= create_group_with_agents(@account, :agent_list => ([@agent.id]))
    params_hash = { :email => email, :description => description, :subject => subject, :priority => 1, :status => 1, :change_type => 1, :impact => 1, :risk => 1, :planned_start_date => "2018-01-10T00:00:00Z", :agent_id => @agent.id, :planned_end_date => "2018-01-11T00:00:00Z", :group_id => @create_group.id }
    params_hash
  end
  def change
    (Itil::Change.last or create_change(change_params))
  end
  def maintenance_window
    (Itil::ChangeWindow.maintenance_windows.last or create_change_window(maintenance_window_params))
  end
  def maintenance_window_with_criteria
    create_change_window(maintenance_window_with_criteria_params)
  end
  def blackout_window
    (Itil::ChangeWindow.blackout_windows.last or create_change_window(blackout_window_params))
  end
  def cab_meeting
    (Itil::ChangeWindow.cab_meetings.last or create_change_window(cab_meeting_params))
  end
  def cab_meeting_params(args = {})
    { type: :cab_meeting, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, last_updated_by: @agent.id, start_time: Time.zone.now.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: ({ additional_info: ({ repeat_info: ({ interval: '1', frequency: 'daily', occurrence_count: 1 }) }), criteria: ({}) }), workspace_id: args[:workspace_id] || Workspace.primary_workspace_display_id }
  end
  def maintenance_window_params(args = {})
    { type: :maintenance_window, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, last_updated_by: @agent.id, start_time: Time.zone.now.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: ({ additional_info: ({ repeat_info: ({ interval: '1', frequency: 'daily', occurrence_count: 1 }) }) }), workspace_id: args[:workspace_id] || Workspace.primary_workspace_display_id, alert_suppression: true }
  end
  def maintenance_window_with_criteria_params(args = {})
    { type: :maintenance_window, name: Faker::Lorem.words(number: 10).join(' '), criteria: [({'name' => 'status', 'operator' => 'is', 'value' => '1'})], description: Faker::Lorem.paragraph, last_updated_by: @agent.id, start_time: Time.zone.now.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: ({ additional_info: ({ repeat_info: ({ interval: '1', frequency: 'daily', occurrence_count: 1 }) }) }), workspace_id: args[:workspace_id] || Workspace.primary_workspace_display_id, alert_suppression: true }
  end
  def blackout_window_params(args = {})
    { type: :blackout_window, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, last_updated_by: @agent.id, start_time: Time.zone.now.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: ({ additional_info: ({ repeat_info: ({ interval: '1', frequency: 'daily', occurrence_count: 1 }) }) }), workspace_id: args[:workspace_id] || Workspace.primary_workspace_display_id }
  end
  def update_window_params(args = {})
    { name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: Time.zone.now.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: ({ additional_info: ({ repeat_info: ({ interval: '1', frequency: 'daily', occurrence_count: 1 }) }) }), workspace_id: args[:workspace_id] || Workspace.primary_workspace_display_id }
  end
  def recurring_maintenance_window_param
    time = Time.now.utc.change(sec: 0)
    { name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: time.strftime('%d-%m-%Y,%I:%M %p'), end_time: (time + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 23 }) }) }) }
  end
  def overlapping_window_params
    random_time = Time.at((rand * Time.now.to_i))
    { :type => :maintenance_events, :start_time => random_time.strftime("%d-%m-%Y,%I:%M %p"), :end_time => (random_time + 15.minutes).strftime("%d-%m-%Y,%I:%M %p"), :change_window => ({ :criteria => ({}) }) }
  end
  def construct_matching_window_params
    { type: :maintenance_events, itil_change: ({ cmdb_requests_attributes: ({ item_ids: '' }), change_window_id: '' }) }
  end
  def construct_calendar_data_params
    { start_date: Time.zone.now.beginning_of_day.ago(1.month).to_s, end_date: Time.zone.now.tomorrow.end_of_month.to_s, filter: 'maintenance_window,blackout_window,itil_changes,cab_meeting', workspace_id: 2 }
  end
  def construct_data_hash(custom_field)
    [{ "condition" => ("itil_change_cust_fields.#{custom_field.column_name}"), "ff_name" => custom_field.name, "operator" => "is_in", "value" => ([custom_field.choices.first[0]]), "type" => "custom_field" }, { "condition" => "status", "operator" => "is_in", "value" => "1", "type" => "default" }]
  end
  def change_params
    subject = Faker::Lorem.words(number: 10).join(" ")
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    @create_group ||= create_group_with_agents(@account, :agent_list => ([@agent.id]))
    params_hash = { :email => email, :subject => subject, :priority => 1, :status => 1, :change_type => 1, :impact => 1, :risk => 1, :planned_start_date => "2018-01-10T00:00:00Z", :planned_end_date => "2018-01-11T00:00:00Z" }
    params_hash
  end
  def construct_map_changes_params
    change = Itil::Change.last
    params = { :type => :maintenance_window, :change_list => change.id, :window_id => maintenance_window.id }
  end
  it 'create maintenance with all fields' do
    post(:create, construct_params(maintenance_window_params({workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})))
    result = parse_response(@response.body)
    assert_response(201)
  end
  it 'create maintenance window and check alert_suppression field' do
    post(:create, construct_params(maintenance_window_params({workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})))
    result = parse_response(@response.body)
    assert_response(201)
    expect(result['maintenance_window']).to include('alert_suppression')
  end
  it 'create maintenance json match' do
    params = maintenance_window_params
    post(:create, construct_params(params))
    params[:start_time] = Time.zone.parse(params[:start_time])
    params[:end_time] = Time.zone.parse(params[:end_time])
    match_json(maintenance_window_pattern(params, Itil::ChangeWindow.maintenance_windows.last))
    assert_response(201)
  end
  it 'update maintenance name' do
    params_hash = { :name => Faker::Lorem.words(number: 10).join(" "), change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 }) }) }) }
    put(:update, construct_params({ :id => maintenance_window.id, :type => :maintenance_window }, params_hash))
    expect((params_hash[:name] == maintenance_window.name)).to(be_truthy)
    assert_response(200)
  end
  it 'update maintenance alert suppression' do
    params_hash = { :alert_suppression => false, change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 }) }) }) }
    put(:update, construct_params({ :id => maintenance_window.id, :type => :maintenance_window }, params_hash))
    expect((params_hash[:alert_suppression] == maintenance_window.alert_suppression)).to(be_truthy)
    assert_response(200)
  end
  it 'update maintenance description' do
    params_hash = { :description => Faker::Lorem.paragraph, change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 }) }) }) }
    put(:update, construct_params({ :id => maintenance_window.id, :type => :maintenance_window }, params_hash))
    expect((params_hash[:description] == maintenance_window.description)).to(be_truthy)
    assert_response(200)
  end
  it 'update maintenance start time' do
    params_hash = { :start_time => Time.now.strftime("%d-%m-%Y,%I:%M %p"), change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 }) }) }) }
    put(:update, construct_params({ :id => maintenance_window.id, :type => :maintenance_window }, params_hash))
    expect((Time.zone.parse(params_hash[:start_time]).utc.to_s == maintenance_window.start_time.strftime("%Y-%m-%d %H:%M:%S %Z"))).to(be_truthy)
    assert_response(200)
  end
  it 'update maintenance end time' do
    params_hash = { :end_time => (Time.now + 15.minutes).strftime("%d-%m-%Y,%I:%M %p"), change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 }) }) }) }
    put(:update, construct_params({ :id => maintenance_window.id, :type => :maintenance_window }, params_hash))
    expect((Time.zone.parse(params_hash[:end_time]).utc.to_s == maintenance_window.end_time.strftime("%Y-%m-%d %H:%M:%S %Z"))).to(be_truthy)
    assert_response(200)
  end
  it 'create maintenance repeat' do
    time = Time.now.utc.change(:sec => 0)
    params = { type: :maintenance_window, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: time.strftime('%d-%m-%Y,%I:%M %p'), end_time: (time + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 }) }) }) }
    post(:create, construct_params(params))
    item = Itil::ChangeWindow.maintenance_windows.last
    Change::RecurrenceWindow.new.perform(:window_id => item.id, :operation => :create, :user_id => get_agent.id)
    windows = Itil::ChangeEvent.last.change_windows
    expect((windows.last.start_time == (time + 4.months))).to(be_truthy)
    expect((windows.length == 5)).to(be_truthy)
    assert_response(201)
  end
  it 'update maintenance repeat' do
    window = maintenance_window.change_event.change_windows.first
    params = { :change_event => ({ :additional_info => ({ :repeat_info => ({ :interval => 1, :frequency => "monthly", :occurrence_count => 8 }) }) }), :update_type => "all_events" }
    put(:update, construct_params({ :id => window.id, :type => :maintenance_window }, params))
    Change::RecurrenceWindow.new.perform(:window_id => window.id, :operation => :update, :user_id => get_agent.id)
    all_windows = maintenance_window.change_event.change_windows
    expect((all_windows.length == 8)).to(be_truthy)
    expect((all_windows.last.start_time == (window.start_time + 7.months))).to(be_truthy)
    assert_response(200)
  end
  it 'update maintenance repeat week' do
    Sidekiq::Testing.inline! do
      # Anchor on Tuesday so window start matches day_list [2,3]; otherwise IceCube yields 9 slots all > start → 10 windows (flaky).
      travel_to(Time.zone.local(2025, 3, 18, 10, 0, 0)) do
        maintenance_window.change_event.destroy
        # occurrence_count 9: IceCube generates 9 occurrences; we exclude the seed (first), so 8 new + 1 seed = 9 total (deterministic)
        params = { change_event: ({ additional_info: ({ repeat_info: ({ interval: 1, frequency: 'weekly', day_list: ([2, 3]), occurrence_count: 9 }) }) }), update_type: 'all_events' }
        put(:update, construct_params({ id: maintenance_window.id, type: :maintenance_window }, params))
        all_windows = maintenance_window.change_event.change_windows
        expect((all_windows.length == 9)).to(be_truthy)
        assert_response(200)
      end
    end
  end
  it 'create repeat' do
    time = Time.now.utc.change(:sec => 0)
    params = { type: :maintenance_window, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: time.strftime('%d-%m-%Y,%I:%M %p'), end_time: (time + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 }) }) }) }
    post(:create, construct_params(params))
    item = Itil::ChangeWindow.last
    Change::RecurrenceWindow.new.perform(:window_id => item.id, :operation => :create, :user_id => get_agent.id)
    windows = Itil::ChangeEvent.last.change_windows
    expect((windows.last.start_time == (time + 4.months))).to(be_truthy)
    expect((windows.length == 5)).to(be_truthy)
    assert_response(201)
  end
  it 'update repeat' do
    params = maintenance_window_params
    post(:create, construct_params(params))
    window = Itil::ChangeWindow.maintenance_windows.last
    params = { change_event: ({ additional_info: ({ repeat_info: ({ interval: 1, frequency: 'monthly', occurrence_count: 8 }) }) }), update_type: 'all_events' }
    put(:update, construct_params({ id: window.id, type: :maintenance_window }, params))
    Change::RecurrenceWindow.new.perform(:window_id => window.id, :operation => :update, :user_id => get_agent.id)
    all_windows = window.change_event.change_windows
    expect((all_windows.length == 8)).to(be_truthy)
    expect((all_windows.last.start_time == (window.start_time + 7.months))).to(be_truthy)
    assert_response(200)
  end
  it 'update repeat week' do
    post(:create, construct_params(maintenance_window_params))
    window = Itil::ChangeWindow.last
    params = { change_event: ({ additional_info: ({ repeat_info: ({ interval: 1, frequency: 'weekly', day_list: ([0, 1, 2, 3, 4, 5, 6]), occurrence_count: 8 }) }) }), update_type: 'all_events' }
    put(:update, construct_params({ id: window.id, type: :maintenance_window }, params))
    Change::RecurrenceWindow.new.perform(:window_id => window.id, :operation => :update, :user_id => get_agent.id)
    all_windows = window.change_event.change_windows
    expect((all_windows.length == 8)).to(be_truthy)
    assert_response(200)
  end
  it 'update maintenance all fields' do
    params_hash = update_window_params
    put(:update, construct_params({ id: maintenance_window.id, type: :maintenance_window }, params_hash))
    maintenance_window.reload
    expect((params_hash[:name] == maintenance_window.name)).to(be_truthy)
    expect((params_hash[:description] == maintenance_window.description)).to(be_truthy)
    expect((Time.zone.parse(params_hash[:start_time]).utc.to_s == maintenance_window.start_time.strftime("%Y-%m-%d %H:%M:%S %Z"))).to(be_truthy)
    expect((Time.zone.parse(params_hash[:end_time]).utc.to_s == maintenance_window.end_time.strftime("%Y-%m-%d %H:%M:%S %Z"))).to(be_truthy)
    assert_response(200)
  end
  it 'show maintenance particular window' do
    get(:show, controller_params(:id => maintenance_window.id, :type => :maintenance_window))
    assert_response(200)
  end
  it 'show maintenance particular window with criteria' do
    get(:show, controller_params(id: maintenance_window_with_criteria.id, type: :maintenance_window))
    assert_response(200)
  end
  it 'show maintenance window and check alert suppression field' do
    get(:show, controller_params(:id => maintenance_window.id, :type => :maintenance_window))
    result = parse_response(@response.body)
    assert_response(200)
    expect(result['maintenance_window']).to include('alert_suppression')
  end
  it 'show maintenance window with standard & custom lookup fields conditions' do
    begin
      test_bo, local_entity = create_test_bo
      std_lookup_field = create_change_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents] })
      custom_lookup_field = create_change_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
      multi_lookup_field = create_change_multi_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id, field_type: 'multi_select' })
      criteria_data = [{name: custom_lookup_field.column_name, data_source: "bo_#{test_bo.id}", getter: 'lookup_fields', operator:'is', value: local_entity.id, field_type:'custom_lookup'},
                       {name: std_lookup_field.column_name, data_source: 'agents', getter: 'lookup_fields', operator: 'is', value: @agent.id.to_s, field_type: 'custom_lookup'},
                       {name: multi_lookup_field.column_name, data_source: "bo_#{test_bo.id}", getter: 'multi_select_fields', operator: 'includes_any', value: [local_entity.id], field_type: 'custom_multi_lookup' }]
      create_change_window(criteria: criteria_data, name: 'Testwindow1', description: 'TestWindow', locked: false, start_time: (Time.now.utc + 20.minutes), end_time: (Time.now.utc + 40.minutes), last_updated_by: @agent.id)
      get(:show, controller_params(id: maintenance_window.id, type: :maintenance_window))
      result = parse_response(@response.body)
      assert_response(200)
      criteria_resp = result['maintenance_window']['change_event']['criteria']
      expect(criteria_resp.size).to eq(3)
      expect(criteria_resp.map { |c| c['name'] }).to include(custom_lookup_field.column_name, std_lookup_field.column_name, multi_lookup_field.column_name)
      expect(criteria_resp.map { |c| c['data_source'] }).to include("bo_#{test_bo.id}", 'agents')
    ensure
      std_lookup_field.destroy
      custom_lookup_field.destroy
    end
  end
  it 'update maintenance json match' do
    params_hash = update_window_params
    put(:update, construct_params({ :id => maintenance_window.id, :type => :maintenance_window }, params_hash))
    params_hash[:start_time] = Time.zone.parse(params_hash[:start_time])
    params_hash[:end_time] = Time.zone.parse(params_hash[:end_time])
    match_json(:success => true, :message => "update_success")
    assert_response(200)
  end
  it 'create blackout with all fields' do
    post(:create, construct_params(blackout_window_params))
    result = parse_response(@response.body)
    assert_response(201)
  end
  it 'create blackout json match' do
    params = blackout_window_params
    post(:create, construct_params(params))
    params[:start_time] = Time.zone.parse(params[:start_time])
    params[:end_time] = Time.zone.parse(params[:end_time])
    expect(response.body).to match_json_expression(blackout_window_pattern(params, Itil::ChangeWindow.blackout_windows.last))
    assert_response(201)
  end
  it 'update blackout name' do
    params_hash = { :name => Faker::Lorem.words(number: 10).join(" "), change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 }) }) }) }
    put(:update, construct_params({ :id => blackout_window.id, :type => :blackout_window }, params_hash))
    expect((params_hash[:name] == blackout_window.name)).to(be_truthy)
    assert_response(200)
  end
  it 'update blackout description' do
    params_hash = { :description => Faker::Lorem.paragraph, change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 }) }) }) }
    put(:update, construct_params({ :id => blackout_window.id, :type => :blackout_window }, params_hash))
    expect((params_hash[:description] == blackout_window.description)).to(be_truthy)
    assert_response(200)
  end
  it 'update blackout start time' do
    params_hash = { :start_time => Time.now.strftime("%d-%m-%Y,%I:%M %p"), change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 }) }) }) }
    put(:update, construct_params({ :id => blackout_window.id, :type => :blackout_window }, params_hash))
    expect((Time.zone.parse(params_hash[:start_time]).utc.to_s == blackout_window.start_time.strftime("%Y-%m-%d %H:%M:%S %Z"))).to(be_truthy)
    assert_response(200)
  end
  it 'update blackout end time' do
    params_hash = { :end_time => (Time.now + 15.minutes).strftime("%d-%m-%Y,%I:%M %p"), change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 }) }) }) }
    put(:update, construct_params({ :id => blackout_window.id, :type => :blackout_window }, params_hash))
    expect((Time.zone.parse(params_hash[:end_time]).utc.to_s == blackout_window.end_time.strftime("%Y-%m-%d %H:%M:%S %Z"))).to(be_truthy)
    assert_response(200)
  end
  it 'create blackout repeat' do
    time = Time.now.utc.change(:sec => 0)
    params = { type: :blackout_window, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: time.strftime('%d-%m-%Y,%I:%M %p'), end_time: (time + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 }) }) }) }
    post(:create, construct_params(params))
    item = Itil::ChangeWindow.last
    Change::RecurrenceWindow.new.perform(:window_id => item.id, :operation => :create, :user_id => get_agent.id)
    windows = Itil::ChangeEvent.last.change_windows
    expect((windows.last.start_time == (time + 4.months))).to(be_truthy)
    expect((windows.length == 5)).to(be_truthy)
    assert_response(201)
  end
  it 'update blackout repeat' do
    window = blackout_window.change_event.change_windows.first
    params = { :change_event => ({ :additional_info => ({ :repeat_info => ({ :interval => 1, :frequency => "monthly", :occurrence_count => 8 }) }) }), :update_type => "all_events" }
    put(:update, construct_params({ :id => window.id, :type => :blackout_window }, params))
    Change::RecurrenceWindow.new.perform(:window_id => window.id, :operation => :update, :user_id => get_agent.id)
    all_windows = blackout_window.change_event.change_windows
    expect((all_windows.length == 8)).to(be_truthy)
    expect((all_windows.last.start_time == (window.start_time + 7.months))).to(be_truthy)
    assert_response(200)
  end
  it 'update blackout repeat week' do
    Sidekiq::Testing.inline! do
      travel_to(Time.zone.local(2025, 3, 18, 10, 0, 0)) do
        maintenance_window.change_event.destroy
        # Fresh blackout so start_time matches weekly day_list (avoid .last from earlier examples on wrong wday).
        bw = create_change_window(blackout_window_params)
        # occurrence_count 9: IceCube generates 9 occurrences; we exclude the seed (first), so 8 new + 1 seed = 9 total (deterministic)
        params = { change_event: ({ additional_info: ({ repeat_info: ({ interval: 1, frequency: 'weekly', day_list: ([2, 3]), occurrence_count: 9 }) }) }), update_type: 'all_events' }
        put(:update, construct_params({ id: bw.id, type: :blackout_window }, params))
        all_windows = bw.change_event.reload.change_windows
        expect((all_windows.length == 9)).to(be_truthy)
        assert_response(200)
      end
    end
  end
  it 'update blackout all fields' do
    params_hash = update_window_params
    put(:update, construct_params({ :id => blackout_window.id, :type => :blackout_window }, params_hash))
    blackout_window.reload
    expect((params_hash[:name] == blackout_window.name)).to(be_truthy)
    expect((params_hash[:description] == blackout_window.description)).to(be_truthy)
    expect((Time.zone.parse(params_hash[:start_time]).utc.to_s == blackout_window.start_time.strftime("%Y-%m-%d %H:%M:%S %Z"))).to(be_truthy)
    expect((Time.zone.parse(params_hash[:end_time]).utc.to_s == blackout_window.end_time.strftime("%Y-%m-%d %H:%M:%S %Z"))).to(be_truthy)
    assert_response(200)
  end
  it 'show blackout particular window' do
    get(:show, controller_params(:id => blackout_window.id, :type => :blackout_window))
    assert_response(200)
  end
  it 'update blackout json match' do
    params_hash = update_window_params
    put(:update, construct_params({ :id => blackout_window.id, :type => :blackout_window }, params_hash))
    params_hash[:start_time] = Time.zone.parse(params_hash[:start_time])
    params_hash[:end_time] = Time.zone.parse(params_hash[:end_time])
    match_json(:success => true, :message => "update_success")
    assert_response(200)
  end
  it 'get all maintenance windows' do
    get(:index, controller_params(:type => :maintenance_window))
    expect((JSON.parse(response.body).keys.first == "maintenance_windows")).to(be_truthy)
    assert_response(200)
  end
  it 'get all blackout windows' do
    get(:index, controller_params(:type => :blackout_window))
    expect((JSON.parse(response.body).keys.first == "blackout_windows")).to(be_truthy)
    assert_response(200)
  end
  it 'show cab particular window' do
    get(:show, controller_params(:id => cab_meeting.id, :type => :cab_meeting))
    expect((JSON.parse(response.body).keys.first == "cab_meeting")).to(be_truthy)
    assert_response(200)
  end
  it 'get all cab meetings' do
    get(:index, controller_params(:type => :cab_meeting))
    expect((JSON.parse(response.body).keys.first == "cab_meetings")).to(be_truthy)
    assert_response(200)
  end
  it 'destroy' do
    params = { :id => maintenance_window.id, :type => :maintenance_window, :delete_type => "curr_event" }
    delete(:destroy, construct_params(params))
    assert_response(200)
    expect(Itil::ChangeWindow.maintenance_windows.find_by(:id => params[:id]).nil?).to(eq(true))
  end
  it 'destroy invalid id' do
    delete(:destroy, construct_params(:id => 786786, :type => :maintenance_window, :delete_type => "curr_event"))
    assert_response(:missing)
    assert_response(404)
  end
  it 'no overlapping maintenance window with no criteria' do
    maintenance_window
    params = overlapping_window_params
    post(:overlapping_windows, construct_params(params))
    response_data = JSON.parse(response.body).symbolize_keys
    expect(false).to(eq(response_data[:match_found]))
  end
  it 'no overlapping blackout window with no criteria' do
    maintenance_window
    params = overlapping_window_params
    post(:overlapping_windows, construct_params(params))
    response_data = JSON.parse(response.body).symbolize_keys
    expect(false).to(eq(response_data[:match_found]))
  end
  it 'no overlapping window with different criteria' do
    maintenance_window
    params = overlapping_window_params
    params[:change_window][:criteria].merge!(:name => "risk", :value => 2, :operator => "is")
    post(:overlapping_windows, construct_params(params))
    response_data = JSON.parse(response.body).symbolize_keys
    expect(false).to(eq(response_data[:match_found]))
  end
  it 'overlapping window with no criteria' do
    allow_any_instance_of(described_class).to receive(:match_criteria).and_return(true)
    post(:create, construct_params(maintenance_window_params))
    params = overlapping_window_params
    params[:change_window][:criteria].merge!(name: 'risk', value: 2, operator: 'is')
    params[:start_time] = Time.now.strftime("%d-%m-%Y,%I:%M %p")
    params[:end_time] = (Time.now + 10.minutes).strftime("%d-%m-%Y,%I:%M %p")
    params[:workspace_id] = Workspace.primary_workspace_display_id
    create_change_window(name: 'Test window', description: 'Test Window', locked: false, start_time: (Time.now.utc + 5.minutes), end_time: (Time.now.utc + 15.minutes), last_updated_by: @agent.id, workspace_id: Workspace.primary_workspace_display_id)
    post(:overlapping_windows, construct_params(params))
    response_data = JSON.parse(response.body).symbolize_keys
    expect(true).to(eq(response_data[:match_found]))
  end
  def create_recurring_maintenance_window
    params = recurring_maintenance_window_param
    post(:create, construct_params({ :type => :maintenance_window }, params))
    last_window = Itil::ChangeWindow.maintenance_windows.last
    Change::RecurrenceWindow.new.perform(:window_id => last_window.id, :operation => :create, :user_id => get_agent.id)
    Itil::ChangeEvent.last.change_windows
  end
  it 'matching maintenance window for recurring window' do
    begin
      windows = create_recurring_maintenance_window
      params = construct_matching_window_params
      post(:matching_windows, construct_params(params))
      result = parse_response(@response.body)
      assert_response(200)
      result_id = result['change_windows'].collect { |window| window['id'] }
      windows_id = windows.pluck(:id)
      expect(result_id).to match_array(windows_id)
    end
  end
  def matching_window_params(args = {})
    { type: 'maintenance_events', itil_change: ({ planned_start_date: ((args[:planned_start_date] or (Time.now.utc + 5.minutes))), planned_end_date: ((args[:planned_end_date] or (Time.now.utc + 50.minutes))) }) }
  end
  def create_change_window(args = {})
    event = current_account.change_events.create(event_type: ((Itil::ChangeEvent::EVENT_TYPES[args[:type]] or 1)), criteria: args[:criteria])
    event.change_windows.create(name: args[:name], description: args[:description], locked: args[:locked], start_time: args[:start_time], end_time: args[:end_time], last_updated_by: args[:last_updated_by], workspace_id: args[:workspace_id] || Workspace.primary_workspace_display_id)
  end
  it 'matching maintenance window' do
    begin
      stub_private_api
      (window = create_change_window(:name => "Test window", :description => "Test Window", :locked => false, :start_time => (Time.now.utc + 20.minutes), :end_time => (Time.now.utc + 40.minutes), :last_updated_by => @agent.id)
      post(:matching_windows, construct_params(matching_window_params))
      assert_response(200)
      result = parse_response(@response.body)["change_windows"]
      result_window = result.select { |change_window| (change_window["id"] == window.id) }&.first
      expect(result_window["show_window"]).to(eq(true)))
      expect(result_window).to include('alert_suppression')
    ensure
      window&.destroy
    end
  end
  it 'matching maintenance window when window is locked' do
    begin
      stub_private_api
      (window = create_change_window(:name => "Test window", :description => "Test Window", :locked => true, :start_time => (Time.now.utc + 20.minutes), :end_time => (Time.now.utc + 40.minutes), :last_updated_by => @agent.id)
      post(:matching_windows, construct_params(matching_window_params))
      assert_response(200)
      result = parse_response(@response.body)["change_windows"]
      result_window = result.select { |change_window| (change_window["id"] == window.id) }&.first
      expect(result_window["show_window"]).to(eq(false)))
    ensure
      window&.destroy
    end
  end
  it 'matching maintenance window when window start time is before current time' do
    begin
      stub_private_api
      (window = create_change_window(:name => "Test window", :description => "Test Window", :locked => false, :start_time => (Time.now.utc - 50.minutes), :end_time => (Time.now.utc - 40.minutes), :last_updated_by => @agent.id)
      post(:matching_windows, construct_params(matching_window_params))
      assert_response(200)
      result = parse_response(@response.body)["change_windows"]
      result_window = result.select { |change_window| (change_window["id"] == window.id) }&.first
      expect(result_window["show_window"]).to(eq(false)))
    ensure
      window&.destroy
    end
  end
  it 'renders matching maintenance window for public API' do
    begin
      window = create_change_window(name: 'Test window', description: 'Test Window', locked: false, start_time: (Time.now.utc + 20.minutes), end_time: (Time.now.utc + 40.minutes), last_updated_by: @agent.id)
      post(:matching_windows, construct_params(matching_window_params))
      assert_response(200)
      result = parse_response(@response.body)["change_windows"]
      result_window = result.select { |change_window| (change_window["id"] == window.id) }&.first
      expect(result_window).not_to include('show_window')
      expect(result_window).not_to include('status_page_ref_id')
    ensure
      window&.destroy
    end
  end
  it 'overlapping blackout window' do
    begin
      current_time = Time.now.utc
      blackout_window = create_change_window(:type => :blackout_window, :name => Faker::Name.name, :description => "Test Window", :locked => false, :start_time => (current_time + 20.minutes), :end_time => (current_time + 40.minutes), :last_updated_by => @agent.id)
      params = change_params
      params[:planned_start_date] = (current_time + 25.minutes).utc.iso8601
      params[:planned_end_date] = (current_time + 35.minutes).utc.iso8601
      matching_window_params = { type: 'blackout_events' }
      matching_window_params[:itil_change] = params
      post(:matching_windows, construct_params(matching_window_params))
      result = parse_response(@response.body)
      assert_response(200)
      expect(result['blackout_found']).to(eq(true))
      expect(result['blackout_window']['name']).to(eq(blackout_window.change_event.change_windows&.first&.name))
      expect(result['blackout_window']['id']).to(eq(blackout_window.change_event.change_windows&.first&.id))
    ensure
      blackout_window.change_event.destroy
    end
  end

  it 'overlapping blackout window not present' do
    current_time = Time.now.utc
    params = change_params
    params[:planned_start_date] = (current_time + 25.minutes).utc.iso8601
    params[:planned_end_date] = (current_time + 35.minutes).utc.iso8601
    matching_window_params = { type: 'blackout_events' }
    matching_window_params[:itil_change] = params
    post(:matching_windows, construct_params(matching_window_params))
    result = parse_response(@response.body)
    assert_response(200)
    expect(result['blackout_found']).to(eq(false))
  end

  it 'calendar data' do
    params = construct_calendar_data_params
    params[:group_id] = @account.groups.first.id
    post(:calendar_data, construct_params({}, params))
    result = parse_response(@response.body)
    assert_response(200)
    response_calendar_filters = result.keys
    params_filters = params[:filter].split(",")
    expect((params_filters - response_calendar_filters)).to(be_empty)
  end
  it 'calendar data without data hash' do
    params = construct_calendar_data_params
    params[:group_id] = @account.groups.first.id
    post(:calendar_data, construct_params({}, params))
    result = parse_response(@response.body)
    assert_response(200)
    response_calendar_filters = result.keys
    params_filters = params[:filter].split(",")
    expect((params_filters - response_calendar_filters)).to(be_empty)
  end
  it 'calendar data with maintanence window' do
    maintenance_window.change_event.destroy
    status_choice = Itil::Status.new(name: '&amp; Low', deleted: 0, status_id: 14)
    allow_any_instance_of(Itil::Change).to receive(:itil_module_status).and_return(status_choice)
    window = create_change_window(name: 'Test window', description: 'Test Window', locked: false, start_time: (Time.now.utc + 5.minutes), end_time: (Time.now.utc + 15.minutes), last_updated_by: @agent.id, workspace_id: Workspace.primary_workspace_display_id)
    params = construct_calendar_data_params
    post(:calendar_data, construct_params({}, params))
    result = parse_response(@response.body)
    assert_response(200)
    response_calendar_filters = result.keys
    params_filters = params[:filter].split(",")
    expect((params_filters - response_calendar_filters)).to(be_empty)
    maintenance_window_ids = result["maintenance_window"].collect { |p| p["id"] }
    expect(maintenance_window_ids.include?(window.id)).to(eq(true))
  end
  it 'calendar data with invalid filter' do
    params = construct_calendar_data_params
    params[:filter] = "invalid_filter"
    post(:calendar_data, construct_params({}, params))
    result = parse_response(@response.body)
    assert_response(400)
  end
  it 'calendar data when itil module feature not present' do
    params = construct_calendar_data_params
    allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
    allow_any_instance_of(Account).to(receive(:features_included?).with(:itil_modules).and_return(false))
    post(:calendar_data, construct_params({}, params))

    assert_response(403)
  end
  it 'calendar data with change fitler params' do
    status_choice = Itil::Status.new(name: '&amp; Low', deleted: 0, status_id: 14)
    allow_any_instance_of(Itil::Change).to receive(:itil_module_status).and_return(status_choice)
    allow_any_instance_of(Itil::Status).to receive(:update_parent).and_return(true)
    custom_field = create_custom_field("change").reload
    params = construct_calendar_data_params
    params[:data_hash] = construct_data_hash(custom_field).to_json
    test_change = change
    test_change.send("#{custom_field.name}=", custom_field.choices[0].first)
    test_change.planned_start_date = Time.now.beginning_of_day.ago(2.days)
    test_change.planned_end_date = Time.now.beginning_of_day.ago(1.days)
    test_change.change_window_id = nil
    test_change.save
    post(:calendar_data, construct_params({}, params))
    result = parse_response(@response.body)
    assert_response(200)
    response_calendar_filters = result.keys
    params_filters = params[:filter].split(",")
    expect((params_filters - response_calendar_filters)).to(be_empty)
    result_id = result["itil_changes"].collect { |p| p["id"] }
    expect((result_id.first == test_change.display_id)).to(be_truthy)
    status_choice.destroy
  end
  it 'map changes' do
    params = construct_map_changes_params
    post(:map_changes, construct_params(params))
    result = parse_response(@response.body)
    expect((Itil::Change.last.planned_start_date == maintenance_window.start_time.utc)).to(be_truthy)
    expect((Itil::Change.last.planned_end_date == maintenance_window.end_time.utc)).to(be_truthy)
  end
  def create_business_rule(option_params = {})
    unless Account.current.business_rules_enabled? then
      Account.current.features.business_rules.create
    end
    @business_rule = Account.current.business_rules.new
    @business_rule.name = Faker::Lorem.words(number: 10).join(" ")
    @business_rule.description = Faker::Lorem.paragraph
    @business_rule.module_type = BusinessRules::Constants::MODULE_TYPE[:change]
    @business_rule.user_type = BusinessRules::Constants::USER_TYPE[:both]
    @business_rule.form_type = 3
    @business_rule.rule_data = (option_params[:rule_data] or { :action_data => ({ :action => ([{ :name => (["change_window_id"]), :property => "disable" }]) }), :condition_data => ({ :all => nil }) })
    @business_rule.state = 3
    @business_rule.flags = 13
    @business_rule.rule_type = 3
    @business_rule.position = 1
    @business_rule.save!
  end
  def destroy_business_rule
    @business_rule.destroy if @business_rule
    if Account.current.business_rules_enabled? then
      Account.current.features.business_rules.destroy
    end
  end
  it 'map changes br failure' do
    begin
      (create_business_rule
      params = construct_map_changes_params
      post(:map_changes, construct_params(params))
      result = parse_response(@response.body)
      assert_response(207)
      expect((result["changes"].first["status"] == 400)).to(be_truthy))
    ensure
      destroy_business_rule
    end
  end
  it 'create maintenance window failure' do
    expect_any_instance_of(Itil::ChangeWindow).to receive(:save!).and_raise(StandardError)
    params = maintenance_window_params
    post(:create, construct_params(params))
    assert_response(500)

  end
  it 'update maintenance window failure' do
    expect_any_instance_of(Itil::ChangeWindow).to receive(:save!).and_raise(StandardError)
    params_hash = { :name => Faker::Lorem.words(number: 10).join(" "), change_event: ({ 'additional_info' => ({ 'repeat_info' => ({ 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 }) }) }) }
    put(:update, construct_params({ :id => maintenance_window.id, :type => :maintenance_window }, params_hash))
    assert_response(500)
  end

  describe '#impacted_services' do
    context 'with ESM feature' do
      let(:response_keys) { %w(id name display_id agent_id group_id created_at updated_at agent_name group_name type_fields impact location_name workspace_id) }

      context 'with invalid params' do
        it 'raises error when type is blackout window' do
          expect do
            get :impacted_services, construct_params({ id: Faker::Number.number(digits: 8), type: :blackout_window })
          end.to(raise_error(ActionController::UrlGenerationError))
        end

        it 'raises error when type is cab meeting' do
          expect do
            get :impacted_services, construct_params({ id: Faker::Number.number(digits: 8), type: :cab_meeting })
          end.to(raise_error(ActionController::UrlGenerationError))
        end

        context 'without proper privileges' do
          before do
            test_role = create_role(privilege_list: [:manage_changes])
            agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
            login_as(agent)
          end

          it 'should not raise error' do
            get :impacted_services, construct_params({ id: maintenance_window.id, type: 'maintenance_window' })
            expect(response).to have_http_status(:ok)
          end
        end

        context 'with proper privileges' do
          before do
            test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_change_lifecycle])
            agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
            login_as(agent)
          end

          it 'renders not found when window is not present' do
            get :impacted_services, construct_params({ id: Faker::Number.number(digits: 8), type: 'maintenance_window' })
            expect(response).to have_http_status(:not_found)
          end
        end
      end

      context 'with valid params' do
        it 'returns empty array when no changes are associated with the window' do
          get :impacted_services, construct_params({ id: maintenance_window.id, type: 'maintenance_window' })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response.headers).not_to include('Link')
          expect(response_hash['impacted_services']).to be_blank
          expect(response_hash['meta']).to eq({ 'total_items' => 0, 'total_pages' => 1, 'current_page' => 1 })
        end

        it 'returns empty array when the change has no impacted services' do
          create_change({ change_window_id: maintenance_window.id })
          get :impacted_services, construct_params({ id: maintenance_window.id, type: 'maintenance_window' })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response_hash['impacted_services']).to be_blank
          expect(response_hash['meta']).to eq({ 'total_items' => 0, 'total_pages' => 1, 'current_page' => 1 })
        end

        context 'when the change has impacted services' do
          before do
            change = create_change({ change_window_id: maintenance_window.id })
            ci = create_config_item({ ci_type_id: @account.ci_types.services.id })
            create_cmdb_request(item: ci, requestable: change, item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service])
          end

          it 'returns impacted services' do
            allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
            get :impacted_services, construct_params({ id: maintenance_window.id, type: 'maintenance_window', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
            expect(response).to have_http_status(:ok)
            response_hash = JSON.parse(response.body)
            expect(response_hash['meta']).to eq({ 'total_items' => 1, 'total_pages' => 1, 'current_page' => 1 })
            expect(response_hash['impacted_services'].size).to eq(1)
            expect(response_hash['impacted_services'].first.keys).to match_array(response_keys)
            expect(response_hash['impacted_services'].first.dig('type_fields', "health_#{Cmdb::CiType.services.id}")).not_to be_nil
          end
        end

        context 'when multiple changes have no impacted services' do
          before do
            3.times { create_change({ change_window_id: maintenance_window.id }) }
          end

          it 'returns empty array' do
            get :impacted_services, construct_params({ id: maintenance_window.id, type: 'maintenance_window' })
            expect(response).to have_http_status(:ok)
            response_hash = JSON.parse(response.body)
            expect(response_hash['impacted_services']).to be_blank
            expect(response_hash['meta']).to eq({ 'total_items' => 0, 'total_pages' => 1, 'current_page' => 1 })
          end
        end

        context 'when the changes have unique impacted services' do
          before do
            3.times do
              change = create_change({ change_window_id: maintenance_window.id })
              ci = create_config_item({ ci_type_id: @account.ci_types.services.id })
              create_cmdb_request(item: ci, requestable: change, item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service])
            end
          end

          it 'returns impacted services' do
            allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
            get :impacted_services, construct_params({ id: maintenance_window.id, type: 'maintenance_window', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
            expect(response).to have_http_status(:ok)
            response_hash = JSON.parse(response.body)
            expect(response_hash['meta']).to eq({ 'total_items' => 3, 'total_pages' => 1, 'current_page' => 1 })
            expect(response_hash['impacted_services'].size).to eq(3)
            expect(response_hash['impacted_services'].first.keys).to match_array(response_keys)
            expect(response_hash['impacted_services'].first.dig('type_fields', "health_#{Cmdb::CiType.services.id}")).not_to be_nil
          end

          context 'with pagination' do
            it 'returns impacted services with link header when there is next page' do
              allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
              get :impacted_services, construct_params({ id: maintenance_window.id, type: 'maintenance_window', per_page: 2, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
              expect(response).to have_http_status(:ok)
              response_hash = JSON.parse(response.body)
              expect(response.headers['Link']).to(eq("<http://#{@request.host}/api/_/maintenance_windows/#{maintenance_window.id}/impacted-services?per_page=2&workspace_id=2&page=2>; rel=\"next\""))
              expect(response_hash['meta']).to eq({ 'total_items' => 3, 'total_pages' => 2, 'current_page' => 1 })
              expect(response_hash['impacted_services'].size).to eq(2)
              expect(response_hash['impacted_services'].first.keys).to match_array(response_keys)
              expect(response_hash['impacted_services'].first.dig('type_fields', "health_#{Cmdb::CiType.services.id}")).not_to be_nil
            end

            it 'returns impacted services without link header when there is no next page' do
              allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
              get :impacted_services, construct_params({ id: maintenance_window.id, type: 'maintenance_window', per_page: 2, page: 2, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
              expect(response).to have_http_status(:ok)
              response_hash = JSON.parse(response.body)
              expect(response.headers).not_to include('Link')
              expect(response_hash['meta']).to eq({ 'total_items' => 3, 'total_pages' => 2, 'current_page' => 2 })
              expect(response_hash['impacted_services'].size).to eq(1)
              expect(response_hash['impacted_services'].first.keys).to match_array(response_keys)
              expect(response_hash['impacted_services'].first.dig('type_fields', "health_#{Cmdb::CiType.services.id}")).not_to be_nil
            end
          end
        end

        context 'when the changes have common impacted services' do
          let(:ci) { create_config_item({ ci_type_id: @account.ci_types.services.id }) }

          before do
            3.times do
              change = create_change({ change_window_id: maintenance_window.id })
              create_cmdb_request(item: ci, requestable: change, item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service])
            end
          end

          it 'returns impacted services' do
            allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
            get :impacted_services, construct_params({ id: maintenance_window.id, type: 'maintenance_window', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
            expect(response).to have_http_status(:ok)
            response_hash = JSON.parse(response.body)
            expect(response_hash['meta']).to eq({ 'total_items' => 1, 'total_pages' => 1, 'current_page' => 1 })
            expect(response_hash['impacted_services'].size).to eq(1)
            expect(response_hash['impacted_services'].first.keys).to match_array(response_keys)
            expect(response_hash['impacted_services'].first.dig('type_fields', "health_#{Cmdb::CiType.services.id}")).not_to be_nil
          end
        end
      end
    end

    context 'with ESM feature' do
      let(:response_keys) { %w(id name display_id agent_id group_id created_at updated_at agent_name group_name type_fields workspace_id impact location_name) }
      let(:primary_ws) { Workspace.primary_workspace }

      context 'with invalid params' do
        it 'renders not found when window is not present' do
          get :impacted_services, construct_params({ id: Faker::Number.number(digits: 8), type: 'maintenance_window' })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'with valid params' do
        let(:maintanence_window) do
          params = maintenance_window_params(workspace: primary_ws)
          create_change_window(params)
        end

        it 'returns empty array when no changes are associated with the window' do
          get :impacted_services, construct_params({ id: maintenance_window.id, type: 'maintenance_window' })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response.headers).not_to include('Link')
          expect(response_hash['meta']).to eq({ 'total_items' => 0, 'total_pages' => 1, 'current_page' => 1 })
          expect(response_hash['impacted_services']).to be_blank
        end

        context 'when the change has impacted services' do
          before do
            change = create_change({ change_window_id: maintenance_window.id, workspace_id: primary_ws.display_id })
            ci = create_config_item({ ci_type_id: @account.ci_types.services.id, workspace_id: primary_ws.display_id })
            create_cmdb_request(item: ci, requestable: change, item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service])
          end

          it 'returns impacted services' do
            allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
            get :impacted_services, construct_params({ id: maintenance_window.id, type: 'maintenance_window', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
            expect(response).to have_http_status(:ok)
            response_hash = JSON.parse(response.body)
            expect(response_hash['meta']).to eq({ 'total_items' => 1, 'total_pages' => 1, 'current_page' => 1 })
            expect(response_hash['impacted_services'].size).to eq(1)
            expect(response_hash['impacted_services'].first.keys).to match_array(response_keys)
            expect(response_hash['impacted_services'].first['workspace_id']).to eq(primary_ws.display_id)
            expect(response_hash['impacted_services'].first.dig('type_fields', "health_#{Cmdb::CiType.services.id}")).not_to be_nil
          end
        end
      end
    end
  end

  describe '#show' do
    context 'with status_page feature' do
      let(:status_page_ref_id) { Faker::Number.number(digits: 8) }
      before do
        @account.features.status_page.create
      end

      after do
        @account.features.status_page.destroy
      end

      context 'with scheduled_maintenance flag' do
        before do
          maintenance_window.update(status_page_ref_id: status_page_ref_id)
        end

        it 'renders maintenance window with status page ref ID for private API' do
          stub_private_api
          get :show, controller_params({ id: maintenance_window.id, type: 'maintenance_window' })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response_hash['maintenance_window']['status_page_ref_id']).to eq(maintenance_window.status_page_ref_id)
        end

        it 'renders maintenance window without status page ref ID for public API' do
          get :show, controller_params({ id: maintenance_window.id, type: 'maintenance_window' })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response_hash['maintenance_window']).not_to include('status_page_ref_id')
        end

        it 'renders blackout window without status page ref ID' do
          get :show, controller_params({ id: blackout_window.id, type: 'blackout_window' })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response_hash['blackout_window']).not_to include('status_page_ref_id')
        end

        it 'renders cab meeting without status page ref ID' do
          get :show, controller_params({ id: cab_meeting.id, type: 'cab_meeting' })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response_hash['cab_meeting']).not_to include('status_page_ref_id')
        end

        it 'should return 404 when blackout window belongs to archived workspace' do
          archived_ws_display_id = @account.workspaces.maximum(:display_id).to_i + 10
          archived_workspace = create_workspaces(name: 'test workspace 2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:archived], template_type: Workspace::TEMPLATE_TYPE[:it], display_id: archived_ws_display_id)
          workspace_admin_role_id = create_role({ name: Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME, account_id: @account.id }).id

          ws_info = {
            workspace_info: [
              { workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles:[{ role_id: workspace_admin_role_id }] },
              { workspace_id: archived_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: workspace_admin_role_id }] }
            ]
          }
          archived_workspace_blackout_window = create_change_window(blackout_window_params({ workspace_id: archived_workspace.display_id }))
          agent = add_test_esm_agent(@account, ws_info)
          login_as(agent)
          get :show, controller_params({ id: archived_workspace_blackout_window.id, type: 'blackout_window' })
          expect(response).to have_http_status(:not_found)
        end

        it 'should return blackout window for workspace admin' do
          workspace_admin_role_id = create_role({ name: Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME, account_id: @account.id }).id

          ws_info = {
            workspace_info: [
              { workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles:[{ role_id: workspace_admin_role_id }] },
            ]
          }
          archived_workspace_blackout_window = create_change_window(blackout_window_params({ workspace_id: Workspace.primary_workspace_display_id }))
          agent = add_test_esm_agent(@account, ws_info)
          login_as(agent)

          get :show, controller_params({ id: archived_workspace_blackout_window.id, type: 'blackout_window' })

          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response_hash['blackout_window']['id']).to eq(archived_workspace_blackout_window.id)
        end
      end

      context 'without scheduled_maintenance flag' do
        it 'renders maintenance window without status page ref ID' do
          get :show, controller_params({ id: maintenance_window.id, type: 'maintenance_window' })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response_hash['maintenance_window']).not_to include('status_page_ref_id')
        end
      end
    end

    context 'without status_page feature' do
      context 'with scheduled_maintenance flag' do
        it 'renders maintenance window without status page ref ID' do
          get :show, controller_params({ id: maintenance_window.id, type: 'maintenance_window' })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response_hash['maintenance_window']).not_to include('status_page_ref_id')
        end
      end

      context 'without scheduled_maintenance flag' do
        it 'renders maintenance window without status page ref ID' do
          get :show, controller_params({ id: maintenance_window.id, type: 'maintenance_window' })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response_hash['maintenance_window']).not_to include('status_page_ref_id')
        end
      end
    end
  end

  describe '#matching_windows' do
    let!(:window) { create_change_window(name: 'Test window', description: 'Test Window', locked: false, start_time: (Time.now.utc + 20.minutes), end_time: (Time.now.utc + 40.minutes), last_updated_by: @agent.id) }

    context 'with status_page feature' do
      let(:status_page_ref_id) { Faker::Number.number(digits: 8) }
      before do
        @account.features.status_page.create
        window.update(status_page_ref_id: status_page_ref_id)
      end

      after do
        @account.features.status_page.destroy
      end

      it 'renders matching window with status page ref ID for private API' do
        stub_private_api
        post :matching_windows, construct_params(matching_window_params)
        expect(response).to have_http_status(:ok)
        response_hash = JSON.parse(response.body)
        result_window = response_hash['change_windows'].select { |change_window| (change_window['id'] == window.id) }&.first
        expect(result_window['status_page_ref_id']).to eq(window.status_page_ref_id)
      end

      it 'renders maintenance window without status page ref ID' do
        post :matching_windows, construct_params(matching_window_params)
        expect(response).to have_http_status(:ok)
        response_hash = JSON.parse(response.body)
        result_window = response_hash['change_windows'].select { |change_window| (change_window['id'] == window.id) }&.first
        expect(result_window).not_to include('status_page_ref_id')
      end

      context 'for mobile request' do
        before do
          @request.user_agent = "#{AppConfig[:app_name]}_Native_Android"
        end

        it 'renders matching window with status page ref ID' do
          post :matching_windows, construct_params(matching_window_params)
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          result_window = response_hash.select { |change_window| change_window['change_window']['id'] == window.id }&.first
          expect(result_window['change_window']['status_page_ref_id']).to eq(window.status_page_ref_id)
        end
      end
    end

    context 'without status_page feature' do
      it 'renders maintenance window without status page ref ID' do
        post :matching_windows, construct_params(matching_window_params)
        expect(response).to have_http_status(:ok)
        response_hash = JSON.parse(response.body)
        result_window = response_hash['change_windows'].select { |change_window| (change_window['id'] == window.id) }&.first
        expect(result_window).not_to include('status_page_ref_id')
      end
    end

    context 'with matching window params' do
      it 'renders maintenance window with alert suppression' do
        post :matching_windows, construct_params(matching_window_params)
        expect(response).to have_http_status(:ok)
        response_hash = JSON.parse(response.body)
        result_window = response_hash['change_windows'].select { |change_window| (change_window['id'] == window.id) }&.first
        expect(result_window).to include('alert_suppression')
      end
    end
  end
  after { nil }
end
