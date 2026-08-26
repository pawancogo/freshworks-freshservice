require_relative '../../spec_helper'

RSpec.describe Change::CabMeetingsController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }
  include(::Change::ChangeWindowsTestHelper)
  include(::Itil::ChangeHelper)
  include WorkspaceHelper
  include Itil::ItilModuleHelper
  before { setup }

  def wrap_cname(params)
    { :change_window => params }
  end
  def cab_meeting
    (Itil::ChangeWindow.cab_meetings.last or create_change_window(cab_meeting_params))
  end
  def stub_and_update_cab_request
    @meeting = cab_meeting
    @meeting_change = change
    @cab_agenda = create_cab_agenda
    controller.instance_variable_set('@item', @meeting)
    allow(controller).to receive(:load_object)
  end

  def change
    change = (Itil::Change.last or create_change(change_params))
    change
  end
  before_all do
    @account.change_events.destroy_all
  end
  def cab_meeting_params
    time = Time.now.utc.change(sec: 0)
    { name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: time.strftime('%d-%m-%Y,%I:%M %p'), end_time: (time + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: { additional_info: { add_to_gcal: false }, criteria: [], reminder_info: { meeting_reminder: { subject: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph }, agenda_reminder: {} } }, cab_agenda: [] }
  end
  def update_cab_params
    { :name => Faker::Lorem.words(number: 10).join(" "), :description => Faker::Lorem.paragraph, :start_time => Time.now.strftime("%d-%m-%Y,%I:%M %p"), :end_time => (Time.now + 15.minutes).strftime("%d-%m-%Y,%I:%M %p"), :change_event => ({ :additional_info => ({ :repeat_info => ({ :interval => 1, :frequency => "daily", :occurrence_count => 1 }) }), :criteria => ({}), :reminder_info => ({ :meeting_reminder => ({ :subject => Faker::Lorem.words(number: 10).join(" "), :description => Faker::Lorem.paragraph }), :agenda_reminder => ({}) }) }) }
  end
  def create_cab_meeting_and_change
    @meeting = create_cab_meeting(Workspace.primary_workspace_display_id)
    @change = create_change
  end
  def destroy_cab_meeting_and_change
    @meeting.destroy
    @change.destroy
  end
  it("create cab with all fields") do
    params = cab_meeting_params
    current_change = change
    params[:cab_agenda] = [{ id: nil, change_id: current_change.id, comments: 'test', position: 1 }]
    post(:create, construct_params({ type: :cab_meeting }, params))
    result = parse_response(response.body)
    assert_response(201)
    assert_equal(result['cab_meeting']['name'], params[:name])
  end
  it("create cab json match") do
    params = cab_meeting_params
    post(:create, construct_params({ type: :cab_meeting }, params))
    params[:start_time] = Time.zone.parse(params[:start_time])
    params[:end_time] = Time.zone.parse(params[:end_time])
    match_json(cab_meeting_pattern(params, Itil::ChangeWindow.cab_meetings.last))
    assert_response(201)
  end
  it("update cab meeting name") do
    params = cab_meeting_params
    params[:name] = Faker::Lorem.words(number: 10).join(" ")
    meeting = cab_meeting
    meeting_change = change
    cab_agenda = create_cab_agenda
    params[:cab_agenda] = [{ id: cab_agenda.id, change_id: meeting_change.id, comments: '', position: 1 }]
    controller.instance_variable_set('@item', meeting)
    allow_any_instance_of(Change::ChangeWindowsController).to receive(:load_object)
    allow_any_instance_of(Itil::ChangeWindow).to receive_message_chain(:cab_agenda, :find).and_return(cab_agenda)
    put(:update, construct_params({ id: meeting.id, type: :cab_meeting }, params))
    meeting.reload
    expect((params[:name] == meeting.name)).to(be_truthy)
    assert_response(200)
  end
  it("update cab meeting description") do
    params = cab_meeting_params
    params[:description] = Faker::Lorem.paragraph
    stub_job_delete
    stub_and_update_cab_request
    put(:update, construct_params({ id: @meeting.id, type: :cab_meeting }, params))
    @meeting.reload
    expect((params[:description] == @meeting.description)).to(be_truthy)
    assert_response(200)
  end
  it("update cab start time") do
    params = cab_meeting_params
    params[:start_time] = Time.zone.now.strftime('%d-%m-%Y,%I:%M %p')
    stub_job_delete
    stub_and_update_cab_request
    put(:update, construct_params({ id: @meeting.id, type: :cab_meeting }, params))
    @meeting.reload
    expect((Time.zone.parse(params[:start_time]).utc.to_s == @meeting.start_time.strftime('%Y-%m-%d %H:%M:%S %Z'))).to(be_truthy)
    assert_response(200)
  end
  it("update cab end time") do
    params = cab_meeting_params
    params[:end_time] = (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p')
    stub_job_delete
    stub_and_update_cab_request
    put(:update, construct_params({ id: @meeting.id, type: :cab_meeting }, params))
    @meeting.reload
    expect((Time.zone.parse(params[:end_time]).utc.to_s == @meeting.end_time.strftime('%Y-%m-%d %H:%M:%S %Z'))).to(be_truthy)
    assert_response(200)
  end
  it("create cab repeat") do
    time = Time.now.utc.change(:sec => 0)
    params = { name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, send_email: Faker::Internet.email, start_time: time.strftime('%d-%m-%Y,%I:%M %p'), end_time: (time + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: { 'additional_info' => { 'repeat_info' => { 'interval' => 1, 'frequency' => 'monthly', 'occurrence_count' => 5 } }, 'reminder_info' => { 'meeting_reminder' => { 'subject' => Faker::Lorem.words(number: 10).join(' '), 'description' => Faker::Lorem.paragraph }, 'agenda_reminder' => {} } }, cab_agenda: [] }
    post(:create, construct_params({ type: :cab_meeting }, params))
    item = Itil::ChangeWindow.last
    meta_properties = { :send_email => Faker::Internet.email }
    Change::RecurrenceWindow.new.perform(:window_id => item.id, :operation => :create, :user_id => get_agent.id, :meta => meta_properties)
    windows = Itil::ChangeEvent.last.change_windows
    expect((windows.last.start_time == (time + 4.months))).to(be_truthy)
    expect((windows.length == 5)).to(be_truthy)
    assert_response(201)
  end
  it("update cab repeat") do
    stub_and_update_cab_request
    window = @meeting.change_event.change_windows.first
    params = { change_event: { additional_info: { repeat_info: { interval: 1, frequency: 'monthly', occurrence_count: 8 } }, reminder_info: { meeting_reminder: { subject: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph }, agenda_reminder: {} } }, update_type: 'all_events'  }
    stub_job_delete
    put(:update, construct_params({ id: window.id, type: :cab_meeting }, params))
    Change::RecurrenceWindow.new.perform(:window_id => window.id, :operation => :update, :user_id => get_agent.id, :meta => "all_events")
    @meeting.reload
    all_windows = @meeting.change_event.change_windows
    expect((all_windows.length == 8)).to(be_truthy)
    expect((all_windows.last.start_time == (window.start_time + 7.months))).to(be_truthy)
    assert_response(200)
  end
  it("update cab all fields") do
    params_hash = cab_meeting_params
    stub_job_delete
    stub_and_update_cab_request
    put(:update, construct_params({ id: @meeting.id, type: :cab_meeting }, params_hash))
    @meeting.reload
    expect((params_hash[:name] == @meeting.name)).to(be_truthy)
    expect((params_hash[:description] == @meeting.description)).to(be_truthy)
    expect((Time.zone.parse(params_hash[:start_time]).utc.to_s == @meeting.start_time.strftime('%Y-%m-%d %H:%M:%S %Z'))).to(be_truthy)
    expect((Time.zone.parse(params_hash[:end_time]).utc.to_s == @meeting.end_time.strftime('%Y-%m-%d %H:%M:%S %Z'))).to(be_truthy)
    assert_response(200)
  end
  it("update cab json match") do
    params_hash = cab_meeting_params
    stub_job_delete
    stub_and_update_cab_request
    put(:update, construct_params({ id: @meeting.id, type: :cab_meeting }, params_hash))
    @meeting.reload
    params_hash[:start_time] = Time.zone.parse(params_hash[:start_time])
    params_hash[:end_time] = Time.zone.parse(params_hash[:end_time])
    match_json(:success => true, :message => "update_success")
    assert_response(200)
  end
  it("associated changes") do
    meeting = cab_meeting
    params_hash = cab_meeting_params
    meeting_change = change
    params_hash[:cab_agenda] = [{ id: nil, change_id: meeting_change.id, comments: '', position: 1 }]
    controller.instance_variable_set('@item', meeting)
    allow_any_instance_of(Change::ChangeWindowsController).to receive(:load_object)
    put(:update, construct_params({ id: meeting.id, type: :cab_meeting }, params_hash))
    get(:associated_changes, params: ({ id: meeting.id, type: :cab_meeting, version: 'v2' }), format: 'json')
    expect(meeting_change.display_id).to(eq(JSON.parse(response.body)["itil_changes"].first["id"]))
    assert_response(200)
  end
  it("associated changes with calendar data") do
    meeting = cab_meeting
    params_hash = cab_meeting_params
    meeting_change = change
    params_hash[:cab_agenda] = [{ :id => nil, :change_id => meeting_change.id, :comments => "", :position => 1 }]
    controller.instance_variable_set('@item', meeting)
    allow_any_instance_of(Change::ChangeWindowsController).to receive(:load_object)
    put(:update, construct_params({ :id => meeting.id, :type => :cab_meeting }, params_hash))

    get(:associated_changes, :params => ({ :id => meeting.id, :type => :cab_meeting, :version => "v2", :calendar_view => true }), :format => "json")
    expect(meeting_change.display_id).to(eq(JSON.parse(response.body)["itil_changes"].first["id"]))
    expect(meeting_change.status_name(true)).to(eq(JSON.parse(response.body)["itil_changes"].first["status"]))
    assert_response(200)
  end
  it("meeting summary") do
    begin
      (params = cab_meeting_params
      create_cab_meeting_and_change
      post(:create, construct_params({ :type => :cab_meeting }, params))
      get(:meeting_summary, :params => ({ :id => @meeting.id, :type => :cab_meeting, :version => "v2" }), :format => "json")
      assert_response(200))
    ensure
      destroy_cab_meeting_and_change
    end
  end
  it("get agenda comment") do
    meeting = cab_meeting
    params_hash = cab_meeting_params
    create_cab_meeting_and_change
    params_hash[:cab_agenda] = [{ id: nil, change_id: @change.id, comments: Faker::Lorem.characters(number: 30), position: 1 }]
    controller.instance_variable_set('@item', meeting)
    allow_any_instance_of(Change::ChangeWindowsController).to receive(:load_object)
    put(:update, construct_params({ id: meeting.id, type: :cab_meeting }, params_hash))
    get(:get_agenda_comment, params: ({ change_id: @change.id, type: :cab_meeting, version: 'v2', id: @meeting.id }), format: 'json')
    expect(params_hash[:cab_agenda].first[:comments]).to(eq(JSON.parse(response.body)))
    assert_response(200)
  end
  it("save agenda comment") do
    begin
      (create_cab_meeting_and_change
      get(:save_agenda_comment, :params => ({ :change_id => @change.id, :type => :cab_meeting, :version => "v2", :id => @meeting.id }), :format => "json")
      expect(response.status).to(eq(200)))
    ensure
      destroy_cab_meeting_and_change
    end
  end
  it("send cab summary") do
    begin
      (create_cab_meeting_and_change
      get(:send_cab_summary, :params => ({ :change_id => @change.id, :type => :cab_meeting, :version => "v2", :id => @meeting.id }), :format => "json")
      expect(response.status).to(eq(200)))
    ensure
      destroy_cab_meeting_and_change
    end
  end
  it("change window drop") do
    begin
      (params = cab_meeting_params
      post(:create, construct_params({ :type => :cab_meeting }, params))
      update_params = update_cab_params
      create_cab_meeting_and_change
      update_params[:cab_agenda] = [{ :id => nil, :change_id => @change.id, :comments => "", :position => 1 }]
      put(:update, construct_params({ :id => @meeting.id, :type => :cab_meeting }, update_params))
      get(:associated_changes, :params => ({ :id => @meeting.id, :type => :cab_meeting, :version => "v2" }), :format => "json")
      update_params[:change_event][:reminder_info][:meeting_reminder] = { :description => "Hi, Here are the details of the CAB meeting.\n        CAB Name: {{cab_meeting.name}}\n        CAB Description: {{cab_meeting.description}}\n        Start Time: {{cab_meeting.start_time}}\n        End Time: {{cab_meeting.end_time}}\n        {{cab_meeting.change_list}}\n        Regards,\n        {{helpdesk_name}} Team" }
      put(:update, construct_params({ :id => @meeting.id, :type => :cab_meeting }, update_params))
      get(:meeting_summary, :params => ({ :id => @meeting.id, :type => :cab_meeting, :version => "v2" }), :format => "json")
      assert_response(200))
    ensure
      destroy_cab_meeting_and_change
    end
  end
  it("delete cab meeting") do
    begin
      (params = cab_meeting_params
      post(:create, construct_params({ :type => :cab_meeting }, params))
      update_params = update_cab_params
      create_cab_meeting_and_change
      update_params[:cab_agenda] = [{ :id => nil, :change_id => @change.id, :comments => "", :position => 1 }]
      put(:update, construct_params({ :id => @meeting.id, :type => :cab_meeting }, update_params))
      get(:associated_changes, :params => ({ :id => @meeting.id, :type => :cab_meeting, :version => "v2" }), :format => "json")
      get(:destroy, :params => ({ :delete_type => "curr_event", :version => "private", :type => :cab_meeting, :id => @meeting.id }), :format => "json"))
    ensure
      destroy_cab_meeting_and_change
    end
  end

  it 'should raise RecordNotSaved exception on CAB meet create' do
    allow_any_instance_of(Itil::ChangeWindow).to receive(:save!).and_raise(ActiveRecord::RecordNotSaved)
    params = cab_meeting_params
    post(:create, construct_params({ type: :cab_meeting }, params))
    assert_response(500)
  end

  it 'should raise RecordNotSaved exception on CAB meet update' do
    params = cab_meeting_params
    params[:name] = Faker::Lorem.words(number: 10).join(' ')
    meeting = cab_meeting
    controller.instance_variable_set('@item', meeting)
    allow_any_instance_of(Change::ChangeWindowsController).to receive(:load_object)
    allow_any_instance_of(Itil::ChangeWindow).to receive(:save).and_raise(ActiveRecord::RecordNotSaved)
    put(:update, construct_params({ id: meeting.id, type: :cab_meeting }, params))
    meeting.reload
    expect((params[:name] == meeting.name)).to(be_falsey)
    assert_response(500)
  end

  def stub_job_delete
    allow_any_instance_of(Change::ChangeWindowsController).to receive(:delete_job).and_return(true)
  end

  def create_cab_meeting(workspace_id = nil)
    change_event = FactoryBot.build(:itil_change_event, account_id: @account.id, event_type: Itil::ChangeEvent::EVENT_TYPES[:cab_meeting], reminder_info: {meeting_reminder: { subject: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph }}, criteria: nil)
    change_event.save
    change_window = FactoryBot.build(:itil_change_window, account_id: @account.id, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, change_event_id: change_event.id, start_time: Time.zone.now, end_time: Time.zone.now + 1.hour, locked: 0, workspace_id: workspace_id, last_updated_by: @account.users.first.id)
    change_window.save
    change_window
  end

  context 'Cases for scheduled CAB meeting' do

    it 'should test get_email_config with ws' do
      @primary_ws = Workspace.primary_workspace
      @primary_ws.make_current
      create_cab_meeting(@primary_ws.display_id)
      item = Itil::ChangeWindow.last
      notifier = Itil::Notifier.new
      notifier.send(:get_email_config, item)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should test get_email_config without ws' do
      @primary_ws = Workspace.primary_workspace
      @primary_ws.make_current
      create_cab_meeting
      item = Itil::ChangeWindow.last
      notifier = Itil::Notifier.new
      notifier.send(:get_email_config, item)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

  end

  context 'ember format validation' do
    before(:each) do
      stub_private_api
      create_cab_meeting_and_change
    end

    it 'should show cab meeting for a change' do
      @meeting.cab_agenda.create({ id: nil, change_id: @change.id, comments: '', position: 1 })
      get(:get_agenda_comment, params: ({ id: @meeting.id, change_id: @change.display_id, type: :cab_meeting, ember: true }), format: 'json')
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)).to match_json_expression(Change::CabAgendaBlueprint.render_as_json(@meeting.cab_agenda.first,  { view: :private_api, root: :cab_agenda }))
    end

    it 'should throw error when invalid change sent' do
      get(:get_agenda_comment, params: ({ id: @meeting.id, change_id: @change.display_id, type: :cab_meeting, ember: true }), format: 'json')
      expect(response).to have_http_status(404)
    end

    it 'should throw error when invalid change id is sent' do
      get(:get_agenda_comment, params: ({ id: @meeting.id, change_id: Time.now.to_i, type: :cab_meeting, ember: true }), format: 'json')
      expect(response).to have_http_status(404)
    end

    it 'should save agenda comment' do
      @meeting.cab_agenda.create({ id: nil, change_id: @change.id, comments: '', position: 1 })
      get(:save_agenda_comment, params: ({ change_id: @change.display_id, type: :cab_meeting, id: @meeting.id, ember: true }), format: 'json')
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    after(:each) do
      stub_public_api
    end
  end
end
