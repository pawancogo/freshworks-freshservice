# frozen_string_literal: true
require 'spec_helper'
RSpec.describe AnnouncementsController, type: :controller, v2_controller: true do
  include AnnouncementTestHelper
  include GroupHelper
  include WorkspaceTestHelper
  include JsonPattern
  CUSTOM_PER_PAGE = 5
  CUSTOM_PAGE_NUMBER = 2
  include ControllerTestHelper
  include ClientHelper
  before { setup }
  it 'announcement update' do
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 45.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    announcement_update = generate_announcement_with_grouped_visibility('scheduled')
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html }) }
    put(:update, params: construct_params({ id: announcement_update.id }, params)[:params])
    assert_response(200)
    announcement = announcement_update.reload
    expect(announcement).to(be_instance_of(Itil::Announcement))
    expect(params[:announcement][:body_html]).to(eq(announcement.posts.first.body_html))
    expect(params[:announcement][:visible_from]).to(eq(announcement.planned_start_date.iso8601))
    expect(params[:announcement][:visible_till]).to(eq(announcement.planned_end_date.iso8601))
  end
  it 'announcement update groups when visibility is not grouped' do
    agent_group = create_group(@account)
    params = { announcement: ({ agent_groups: ([agent_group.id]) }) }
    test_announcement = generate_announcements(1, 1)
    put(:update, params: construct_params({ id: test_announcement.id }, params)[:params])
    assert_response(400)
    expect(JSON.parse(response.body)).to(eq('description' => 'Validation failed', 'errors' => ([{ 'field' => 'agent_groups', 'message' => 'must be blank', 'code' => 'invalid_value' }])))
  end
  it 'announcement create' do
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(200)
    announcement = @account.itil_announcements.find_by(title: title)
    expect(announcement).to(be_instance_of(Itil::Announcement))
    expect(params[:announcement][:body_html]).to(eq(announcement.posts.first.body_html))
    expect(params[:announcement][:visible_from]).to(eq(announcement.planned_start_date.iso8601))
    expect(params[:announcement][:visible_till]).to(eq(announcement.planned_end_date.iso8601))
  end
  it 'announcement update fail after successful prevalidation' do
    begin
      (allow_any_instance_of(ApiAnnouncementValidation).to(receive(:valid?).and_return(true))
       allow_any_instance_of(AnnouncementDelegator).to(receive(:valid?).and_return(true))
       test_announcement = generate_announcements(1, 1)
       test_announcement.save
       params = { announcement: ({ title: '  ' }) }
       put(:update, params: construct_params({ id: test_announcement.id }, params)[:params])
       expect(JSON.parse(response.body)).to(eq('description' => 'Validation failed', 'errors' => ([{ 'field' => 'title', 'message' => "It should not be blank as this is a mandatory field", 'code' => 'invalid_value' }])))
       assert_response(400, response.body))
    end
  end
  it 'announcement update fail for post after successful prevalidation' do
    begin
      (allow_any_instance_of(ApiAnnouncementValidation).to(receive(:valid?).and_return(true))
       allow_any_instance_of(AnnouncementDelegator).to(receive(:valid?).and_return(true))
       test_announcement = generate_announcements(1, 1)
       test_announcement.save
       post_without_body_html = Post.new(topic: test_announcement, user: test_announcement.user)
       allow_any_instance_of(Itil::Announcement).to(receive(:first_post).and_return(post_without_body_html))
       params = { announcement: ({ title: 'test' }) }
       put(:update, params: construct_params({ id: test_announcement.id }, params)[:params])
       expect(JSON.parse(response.body)).to(eq('description' => 'Validation failed', 'errors' => ([{ 'field' => 'body_html', 'message' => "It should not be blank as this is a mandatory field", 'code' => 'invalid_value' }])))
       assert_response(400, response.body))
    end
  end
  it 'announcement destroy' do
    test_announcement = generate_announcements(1, 1)
    test_announcement.save
    delete(:destroy, params: construct_params(id: test_announcement.id)[:params])
    assert_response(204)
  end
  it 'announcement destroy when item not found' do
    delete(:destroy, params: construct_params(id: -1)[:params])
    assert_response(404)
  end
  it 'announcement create failed after successful prevalidation' do
    begin
      (allow_any_instance_of(ApiAnnouncementValidation).to(receive(:valid?).and_return(true))
       allow_any_instance_of(AnnouncementDelegator).to(receive(:valid?).and_return(true))
       body_html = Faker::Lorem.paragraph
       start_date = (Time.now.utc + 5.minutes).iso8601
       end_date = (Time.now.utc + 1.day).iso8601
       params = { announcement: ({ title: '', visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html }) }
       post(:create, params: construct_params({}, params)[:params])
       expect(JSON.parse(response.body)).to(eq('description' => 'Validation failed', 'errors' => ([{ 'field' => 'title', 'message' => "It should not be blank as this is a mandatory field", 'code' => 'invalid_value' }])))
       assert_response(400, response.body))
    ensure

    end
  end
  it 'announcement create with valid slack params' do
    begin
      (allow_any_instance_of(Account).to(receive(:installed_app_data).with(:service_bot_slack).and_return(true))
       allow_any_instance_of(Post).to(receive(:post_to_yammer).and_return(false))
       login_admin
       title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
       body_html = Faker::Lorem.paragraph
       start_date = (Time.now.utc + 5.minutes).iso8601
       end_date = (Time.now.utc + 1.day).iso8601
       params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html, additional_config: ({ slack: ({ channel_ids: ([1234, 567]), send_as: @agent.email, enabled: true }) }) }) }
       post(:create, params: construct_params({}, params)[:params])
       assert_response(200))
    ensure

    end
  end
  it 'announcement create when slack is not installed' do
    begin
      (allow_any_instance_of(Account).to(receive(:installed_app_data).with(:service_bot_slack).and_return(false))
       login_admin
       title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
       body_html = Faker::Lorem.paragraph
       start_date = (Time.now.utc + 5.minutes).iso8601
       end_date = (Time.now.utc + 1.day).iso8601
       params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html, additional_config: ({ slack: ({ channel_ids: ([1234, 567]), send_as: @agent.email, enabled: true }) }) }) }
       post(:create, params: construct_params({}, params)[:params])
       assert_response(400)
       expect(JSON.parse(response.body)['errors'][0]['message']).to(eq('must be blank when Servicebot for slack is not integrated')))
    ensure

    end
  end
  it 'update when slack enabled to true when slack is not installed' do
    begin
      (params = { announcement: ({ additional_config: ({ slack: ({ enabled: true }) }) }) }
       test_announcement = generate_announcements(1, 1)
       allow_any_instance_of(Account).to(receive(:installed_app_data).with(:service_bot_slack).and_return(false))
       put(:update, params: construct_params({ id: test_announcement.id }, params)[:params])
       assert_response(400, response.body)
       expect(JSON.parse(response.body).deep_symbolize_keys).to(eq(description: 'Validation failed', errors: ([{ field: 'slack_enabled', message: 'must be false when Servicebot for Slack is not integrated.', code: 'invalid_value' }]))))
    ensure

    end
  end
  it 'update slack enabled to false when slack is not installed' do
    begin
      (allow_any_instance_of(Account).to(receive(:installed_app_data).with(:service_bot_slack).and_return(false))
       allow_any_instance_of(Post).to(receive(:post_to_yammer).and_return(false))
       params = { announcement: ({ additional_config: ({ slack: ({ enabled: false }) }) }) }
       test_announcement = generate_announcements(1, 1)
       put(:update, params: construct_params({ id: test_announcement.id }, params)[:params])
       assert_response(200))
    ensure

    end
  end
  it 'update other slack info when slack is not installed' do
    begin
      (params = { announcement: ({ additional_config: ({ slack: ({ channel_ids: ([1, 2, 3]) }) }) }) }
       test_announcement = generate_announcements(1, 1)
       test_announcement.additional_config = { slack: ({ enabled: true }) }
       test_announcement.save
       allow_any_instance_of(Account).to(receive(:installed_app_data).with(:service_bot_slack).and_return(false))
       put(:update, params: construct_params({ id: test_announcement.id }, params)[:params])
       assert_response(400, response.body)
       expect(JSON.parse(response.body).deep_symbolize_keys).to(eq(description: 'Validation failed', errors: ([{ field: 'slack_enabled', message: 'must be false when Servicebot for Slack is not integrated.', code: 'invalid_value' }]))))
    ensure

    end
  end
  it 'announcement create with invalid send as' do
    begin
      (allow_any_instance_of(Account).to(receive(:installed_app_data).with(:service_bot_slack).and_return(true))
       title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
       body_html = Faker::Lorem.paragraph
       start_date = (Time.now.utc + 5.minutes).iso8601
       end_date = (Time.now.utc + 1.day).iso8601
       params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html, additional_config: ({ slack: ({ channel_ids: ([1234, 567]), send_as: 'invalidEmail' }) }) }) }
       post(:create, params: construct_params({}, params)[:params])
       assert_response(400)
       expect(JSON.parse(response.body)['errors'][0]['message']).to(eq("It should be in the 'valid email address' format")))
    ensure

    end
  end
  it 'announcement create with invalid send as email' do
    begin
      (allow_any_instance_of(Account).to(receive(:installed_app_data).with(:service_bot_slack).and_return(true))
       login_admin
       title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
       body_html = Faker::Lorem.paragraph
       start_date = (Time.now.utc + 5.minutes).iso8601
       end_date = (Time.now.utc + 1.day).iso8601
       params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html, additional_config: ({ slack: ({ channel_ids: ([1234, 567]), send_as: 'dummy@dummy.com' }) }) }) }
       post(:create, params: construct_params({}, params)[:params])
       assert_response(400)
       expect(JSON.parse(response.body)['errors'][0]['message']).to(eq("Only logged in user's email is allowed for send_as")))
    ensure

    end
  end
  it 'announcement create none visibility' do
    begin
      (allow_any_instance_of(Account).to(receive(:installed_app_data).with(:service_bot_slack).and_return(true))
       allow_any_instance_of(Post).to(receive(:post_to_yammer).and_return(false))
       title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
       body_html = Faker::Lorem.paragraph
       start_date = (Time.now.utc + 5.minutes).iso8601
       end_date = (Time.now.utc + 1.day).iso8601
       params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'none', body_html: body_html, additional_config: ({ slack: ({ channel_ids: ([1234, 567]), enabled: true }) }) }) }
       post(:create, params: construct_params({}, params)[:params])
       assert_response(200))
    ensure

    end
  end
  it 'not allow any groups when visibility is not grouped visibility' do
    stub_public_api
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', agent_groups: ([1]), body_html: body_html, additional_config: ({ slack: ({ channel_ids: ([1234, 567]) }) }) }) }
    post(:create, params: construct_params({}, params)[:params])
    expect(JSON.parse(response.body)['errors'][0]).to(eq('field' => 'agent_groups', 'message' => 'must be blank', 'code' => 'invalid_value'))
    assert_response(400)
  end
  it 'announcement create with portal visible' do
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html, visible_in_portal: true }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(200)
  end
  it 'announcement create with agent groups' do
    stub_public_api
    agent_group = create_group(@account)
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'grouped_visibility', body_html: body_html, agent_groups: ([agent_group.id]) }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(200)
  end
  it 'announcement create with agent groups private' do
    stub_private_api
    agent_group = create_group(@account)
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'grouped_visibility', body_html: body_html, agent_groups: ([agent_group.id]) }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(200)
    stub_public_api
  end
  it 'visibility everyone with group visibility options' do
    stub_public_api
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html, grouped_visibility_options: 'all_agents' }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(400)
    expect(JSON.parse(response.body)['errors']).to(eq([{ 'field' => 'grouped_visibility_options', 'message' => 'must be blank', 'code' => 'invalid_value' }]))
  end
  it 'all agents with group visibility options' do
    stub_public_api
    agent_group = create_group(@account)
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'grouped_visibility', body_html: body_html, agent_groups: ([agent_group.id]), grouped_visibility_options: 'all_agents' }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(200)
    expect(JSON.parse(response.body)['announcement']['grouped_visibility_options']).to(eq('all_agents'))
  end
  it 'invalid group visibility options' do
    stub_public_api
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'grouped_visibility', body_html: body_html, agent_groups: ([1]), grouped_visibility_options: 'invalid_option' }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(400)
    expect(JSON.parse(response.body)['errors'][0]['message']).to(eq("It should be one of these values: 'all_requesters,all_agents'"))
  end
  it 'announcement create private api' do
    stub_private_api
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(200)
    announcement = @account.itil_announcements.find_by(title: title)
    expect(announcement).to(be_instance_of(Itil::Announcement))
    expect(params[:announcement][:body_html]).to(eq(announcement.posts.first.body_html))
    expect(params[:announcement][:visible_from].to_time).to(eq(announcement.planned_start_date))
    expect(params[:announcement][:visible_till].to_time).to(eq(announcement.planned_end_date))
    stub_public_api
  end
  it 'announcement create with big title' do
    title = 'a' * 256
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(400)
    response_data = parse_response(response.body)
    expect('title').to(eq(response_data['errors'][0]['field']))
    expect('invalid_value').to(eq(response_data['errors'][0]['code']))
  end
  it 'esm unread announcements' do
    begin
      (obj = AnnouncementsController.new
       response = obj.safe_send(:unread_announcement_params)
       expect(true).to(eq(response[:only].include?(:workspace_id))))
    ensure

    end
  end
  it 'announcement create with max length' do
    title = (Faker::Lorem.paragraph * 5)[(1..255)]
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(200)
    announcement = @account.itil_announcements.find_by(title: title)
    expect(announcement).to(be_instance_of(Itil::Announcement))
  end
  it 'announcement create without group and departments' do
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, body_html: body_html, visible_from: start_date, visible_till: end_date, visibility: 'grouped_visibility', groups: ([]), departments: ([]), agent_groups: ([]) }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(400)
    response_data = parse_response(response.body).deep_symbolize_keys
    expect('At least 1 group or department must be present').to(eq(response_data[:errors][0][:message]))
  end
  it 'announcement create with non existing group and departments' do
    stub_public_api
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    group = (Account.current.requester_groups.ids.max + 1000)
    department = (Account.current.departments.ids.max + 1000)
    agent_group = (Account.current.groups.ids.max + 1000)
    params = { announcement: ({ title: title, body_html: body_html, visible_from: start_date, visible_till: end_date, visibility: 'grouped_visibility', groups: ([group]), departments: ([department]), agent_groups: ([agent_group]) }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(400)
    response_data = parse_response(response.body).deep_symbolize_keys
    expect("These Department IDs do not exist : #{department}").to(eq(response_data[:errors][0][:message]))
    expect("These Group IDs do not exist : #{group}").to(eq(response_data[:errors][1][:message]))
    expect("These Group IDs do not exist : #{agent_group}").to(eq(response_data[:errors][2][:message]))
  end
  it 'announcement create without group and departments when visibility is grouped visibility' do
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, body_html: body_html, visible_from: start_date, visible_till: end_date, visibility: 'grouped_visibility', groups: ([]), departments: ([]) }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(400)
    response_data = parse_response(response.body).deep_symbolize_keys
    expect('At least 1 group or department must be present').to(eq(response_data[:errors][0][:message]))
  end
  (Itil::Announcement::FILTERS - ['unread']).each do |state|
    define_method("test_with_different_index - #{state}") do
      32.times { generate_announcement_with_grouped_visibility(state) }
      get(:index, params: controller_params(state: state)[:params])
      if state.to_sym != :all then
        announcements = @account.itil_announcements.send("#{state}_announcements").limit(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page] + 1)
      else
        announcements = @account.itil_announcements.order('planned_start_date DESC').limit(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page] + 1)
      end
      assert_response(200)
      response = parse_response(@response.body)
      expect(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]).to(eq(response['announcements'].size))
      expect(announcements.first.posts.first.body).to(eq(response['announcements'].first['body']))
      expect(announcements[(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page] - 1)].posts.first.body).to(eq(response['announcements'].last['body']))
      expect(response).to_not include(announcements.last.posts.first.body)
    end
  end
  it 'announcement index unread' do
    per_page = ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
    32.times { generate_announcement_with_grouped_visibility('all') }
    read_ids = [@account.itil_announcements.first.id]
    allow(BaseRedis).to(receive(:smembers).and_return(read_ids))
    get(:index, params: controller_params(state: 'unread')[:params])
    unread = @account.itil_announcements.unread_active_announcements(read_ids)

    assert_response(200)
    response = parse_response(@response.body)
    response_bodies = response['announcements'].map { |a| a['body'] }
    unread_bodies = unread.limit(50).map { |a| a.posts.first.body }

    expect(response['announcements'].size).to eq(per_page)
    response_bodies.each { |body| expect(unread_bodies).to include(body) }
    expect(response_bodies.uniq.size).to eq(response_bodies.size)
  end
  it 'announcement show' do
    announcement = generate_announcement_with_grouped_visibility('all')
    get(:show, params: construct_params(id: announcement.id)[:params])
    announcement_from_db = @account.itil_announcements.last
    assert_response(200)
    response = parse_response(@response.body)
    expect(announcement_from_db.posts.first.body).to(eq(response['announcement']['body']))
  end
  it 'announcement create with not active workspace should fail' do
    begin
      (draft_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:draft], primary: false)

       post(:create, params: construct_params({}, announcement: announcement_params(workspace_id: draft_workspace.display_id))[:params])
       assert_response(400)
       match_json([bad_request_error_pattern('workspace_id', :inactive_workspace_id, module_name: 'Announcements')]))
    ensure

    end
  end
  it 'announcement create without workspace id should set workspace as primary workspace' do
    begin
      (
      post(:create, params: construct_params({}, announcement: announcement_params)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(@account.workspaces.primary_workspace.display_id).to(eq(response['announcement']['workspace_id'])))
    ensure

    end
  end

  context 'when user has insufficient privilege' do
    before(:each) do
      now = (Time.now.to_f * 1000).to_i
      test_role = create_role({name: "role #{now}", privilege_list: %w[manage_tickets]})
      user = add_test_agent(@account, {role: test_role.id})
      login_as(user)
    end

    it 'should not create announcement without workspace_id' do
      post(:create, params: construct_params({}, announcement: announcement_params)[:params])
      expect(response).to have_http_status(:forbidden)
    end

    it 'should not create announcement with workspace_id' do
      active_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false)
      post(:create, params: construct_params({}, announcement: announcement_params(workspace_id: active_workspace.display_id))[:params])
      expect(response).to have_http_status(:forbidden)
    end
  end

  context 'when user has sufficient privilege' do
    before(:each) do
      now = (Time.now.to_f * 1000).to_i
      test_role = create_role({name: "role #{now}", privilege_list: %w[create_announcements]})
      user = add_test_agent(@account, {role: test_role.id})
      login_as(user)
    end

    it 'should create announcement without workspace_id' do
      post(:create, params: construct_params({}, announcement: announcement_params)[:params])
      expect(response).to have_http_status(:ok)
      expect(parsed_response['announcement']['workspace_id']).to eq(@account.workspaces.primary_workspace.display_id)
    end

    it 'should create announcement with workspace_id' do
      active_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false)
      post(:create, params: construct_params({}, announcement: announcement_params(workspace_id: active_workspace.display_id))[:params])
      expect(response).to have_http_status(:ok)
      expect(parsed_response['announcement']['workspace_id']).to eq(active_workspace.display_id)
    end
  end

  it 'announcement create in workspace with create announcement' do
    begin
      (
      params = announcement_params(workspace_id: @account.workspaces.primary_workspace.display_id)
      post(:create, params: construct_params({}, announcement: params)[:params])
      assert_response(200)
      response = parse_response(@response.body)
      expect(params[:workspace_id]).to(eq(response['announcement']['workspace_id'])))
    ensure

    end
  end
  it 'announcement update with managed by as nil should fail' do
    begin
      (
      test_announcement = generate_announcements(1, 1)
      test_announcement.save
      put(:update, params: construct_params({ id: test_announcement.id }, title: 'updated title', workspace_id: nil)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern('workspace_id', :datatype_mismatch, expected_data_type: 'Integer', prepend_msg: :input_received, given_data_type: 'Null', code: :datatype_mismatch)]))
    ensure

    end
  end
  it 'announcement update to another workspace' do
    active_workspace1 = create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
    active_workspace2 = create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
    test_announcement = generate_announcements(1, 1, workspace_id: active_workspace1.display_id)
    test_announcement.save
    role_id = Role.find_by(name: 'IT Supervisor').id
    ws_info = {
      workspace_info: [
        { workspace_id: active_workspace1.display_id, observer_of: [], roles: [{ role_id: role_id }] },
        { workspace_id: active_workspace2.display_id, observer_of: [], roles: [{ role_id: role_id }] }
      ], role: role_id
    }
    test_agent = add_test_esm_agent(@account, ws_info)
    login_as(test_agent)
    skip('workspace unavailable') unless active_workspace2
    put(:update, params: construct_params({ id: test_announcement.id }, title: 'updated title', workspace_id: active_workspace2.display_id)[:params])
    assert_response(200)
    expect(test_announcement.reload.workspace_id).to(eq(active_workspace2.display_id))

  end

  it 'update should fail when Agent dont have access for that workspace' do
    active_workspace1 = create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
    active_workspace2 = create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
    test_announcement = generate_announcements(1, 1, workspace_id: active_workspace1.display_id)
    test_announcement.save
    role_id = Role.find_by(name: 'IT Supervisor').id
    ws_info = {
      workspace_info: [
        { workspace_id: active_workspace2.display_id, observer_of: [], roles: [{ role_id: role_id }] }
      ], role: role_id
    }
    test_agent = add_test_esm_agent(@account, ws_info)
    login_as(test_agent)
    put(:update, params: construct_params({ id: test_announcement.id }, workspace_id: active_workspace2.display_id)[:params])
    assert_response(403)
  ensure
    active_workspace1&.destroy
    active_workspace2&.destroy
  end

  context 'Api filters' do
    before(:each) do

      @active_workspace1 = create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
      @active_workspace2 = create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
      @test_announcement1 = generate_announcements(1, 1, workspace_id: @active_workspace1.display_id)
      @test_announcement1.save
      @test_announcement2 = generate_announcements(1, 1, workspace_id: @active_workspace2.display_id)
      @test_announcement2.save
    end
    it 'should filter the records based on workspace_id' do
      get(:index, params: controller_params(workspace_id: @active_workspace2.display_id)[:params])
      assert_response(200)
      res = JSON[response.body].with_indifferent_access[:announcements]
      res.size.should be_eql(1)
      res.first['id'].should be_eql(@test_announcement2.id)
    ensure

    end

    it 'should return records from user accessible workspaces if workspace id is passed as 0' do
      get(:index, params: controller_params(workspace_id: 0)[:params])
      assert_response(200)
      res = JSON[response.body].with_indifferent_access[:announcements]
      res.size.should be_eql(2)
      ws_ids = res.map { |rec| rec['workspace_id'] }
      expect(ws_ids.sort == [@active_workspace1.display_id, @active_workspace2.display_id].sort).to be(true)
    ensure

    end

    it 'should throw an error when passing workspace id as 1' do
      get(:index, params: controller_params(workspace_id: 1)[:params])
      assert_response(400)
    end

    it 'announcement validation to be skipped for private api' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      stub_private_api
      allow_any_instance_of(AnnouncementsController).to receive(:private_api?).and_return(true)
      active_workspace1 = create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
      test_announcement = generate_announcements(1, 1, workspace_id: active_workspace1.display_id)
      test_announcement.save
      archived_workspace = create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:archived])
      put(:update,
          params: construct_params({ id: test_announcement.id }, title: 'updated title',
                                                                 workspace_id: archived_workspace.display_id)[:params])
      assert_response(400)
    end
  end

  it 'announcement update to deleted workspace' do
    begin
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      active_workspace1 = create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
      test_announcement = generate_announcements(1, 1, workspace_id: active_workspace1.display_id)
      test_announcement.save
      archived_workspace = create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:archived])
      put(:update, params: construct_params({ id: test_announcement.id }, title: 'updated title', workspace_id: archived_workspace.display_id)[:params])

      assert_response(400)
      match_json([bad_request_error_pattern('workspace_id', :user_workspace_mismatch)])
    ensure

    end
  end
  it 'announcement update to another unaccessible workspace' do
    begin
      create_workspace_ticket_field
      create_change_workspace_field

      to_update_workspace_id = (Workspace.primary_workspace.display_id or create_workspace(primary: true, state: Workspace::WORKSPACE_STATE[:active]).display_id)
      test_workspace = create_workspace(primary: false, state: Workspace::WORKSPACE_STATE[:active])
      user = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      user.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: test_workspace.display_id}).call
      end
      login_as(user)
      allow(@controller).to(receive(:check_privilege).and_return(true))
      test_announcement = generate_announcements(1, 1, workspace_id: test_workspace.display_id)
      test_announcement.save
      allow_any_instance_of(User).to(receive(:privilege?).with(:create_announcements, nil, options: { workspace_id: to_update_workspace_id }).and_return(false))
      put(:update, params: construct_params({ id: test_announcement.id }, title: 'updated title', workspace_id: to_update_workspace_id)[:params])

      assert_response(400, response.body)
      match_json([bad_request_error_pattern('workspace_id', :user_workspace_mismatch)])
    end
  end
  it 'announcement update to workspace without create announcement should fail' do
    skip('agent role not setup')
    test_announcement = generate_announcements(1, 1)
    put(:update, params: construct_params({ id: test_announcement.id }, workspace_id: 234)[:params])

    assert_response(400)
    match_json([bad_request_error_pattern('workspace_id', :inactive_workspace_id, module_name: 'Announcements')])
  end
  it 'announcement create should only create managed by in workspaces with create announcement privilege' do
    skip('agent role not setup')
    test_workspace = create_workspace(primary: false)
    stub_private_api
    params = announcement_params(workspace_id: test_workspace.display_id)
    post(:create, params: construct_params({ version: 'private' }, announcement: params)[:params])
    assert_response(403)
    test_workspace&.destroy
    stub_public_api
  end
  it 'announcement create with invalid resource should fail' do
    begin
      (
      allow(@controller).to(receive(:resource).and_return('invalid_resource'))
      post(:create, params: construct_params({}, announcement: announcement_params(workspace_id: Workspace.primary_workspace.display_id))[:params])

      assert_response(403))
    ensure

    end
  end
  it 'announcement create should not create in workspace without create announcement privilege' do
    begin
      (skip('agent role not setup')
       stub_private_api
       params = announcement_params(workspace_id: 999999999)

       post(:create, params: construct_params({ version: 'private' }, announcement: params)[:params])

       match_json([bad_request_error_pattern('workspace_id', "can't be blank")]))
    ensure
      (
      stub_public_api)
    end
  end
  it 'announcement update should only update announcement in worspaces with edit announcement privilege' do
    skip('agent role not setup')
    stub_private_api
    params = announcement_params
    post(:create, params: construct_params({ version: 'private' }, announcement: params)[:params])
    stub_public_api
  end
  it 'update announcement owned by agent' do
    user = add_test_agent(@account, role: Role.find_by(name: 'IT Supervisor').id)
    login_as(user)
    announcement = generate_announcement_with_grouped_visibility('scheduled')
    announcement.update_column(:user_id, user.id)
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.zone.now.to_i}"
    body_html = "#{Faker::Lorem.paragraph}-#{Time.zone.now.to_i}"
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, body_html: body_html }) }
    put(:update, params: construct_params({ id: announcement.id }, params)[:params])
    assert_response(200)
    expect(title).to(eq(announcement.reload.title))
  end

  it 'update announcement owned by agent when role has privilege restriction to create_announcements' do
    now = (Time.now.to_f * 1000).to_i
    test_role = create_role({
                              name: "role #{now}",
                              privilege_list: %w[manage_tickets view_problems create_problems edit_problems delete_problems manage_problem_tasks create_announcements edit_announcements_false analytics_view_tickets]
                            })
    user = add_test_agent(@account, {role: test_role.id})
    login_as(user)
    post(:create, params: construct_params({}, announcement: announcement_params)[:params])
    res = JSON[response.body].with_indifferent_access[:announcement]
    announcement = @account.itil_announcements.find_by(id: res['id'])
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.zone.now.to_i}"
    body_html = "#{Faker::Lorem.paragraph}-#{Time.zone.now.to_i}"
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html }) }
    put(:update, params: construct_params({ id: announcement.id }, params)[:params])
    assert_response(200)
    expect(title).to(eq(announcement.reload.title))
  end
  it 'active announcement update' do
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 45.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    announcement_update = generate_announcements(1, 1)
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html }) }
    put(:update, params: construct_params({ id: announcement_update.id }, params)[:params])
    assert_response(400)
    response_data = parse_response(response.body).deep_symbolize_keys
    expect('cannot be updated for an active announcement').to(eq(response_data[:errors][0][:message]))
  end
  it 'update announcement not owned by agent' do
    user = add_agent(@account)
    login_as(user)
    announcement = generate_announcement_with_grouped_visibility('scheduled')
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.zone.now.to_i}"
    body_html = "#{Faker::Lorem.paragraph}-#{Time.zone.now.to_i}"
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, body_html: body_html }) }
    put(:update, params: construct_params({ id: announcement.id }, params)[:params])
    assert_response(403)
  end
  it 'announcement update enqueues mail worker' do
    Sidekiq::Worker.clear_all
    announcement_update = generate_announcement_with_grouped_visibility
    params = { announcement: ({ title: ("#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"), visibility: 'everyone', body_html: Faker::Lorem.paragraph, send_email: true, additional_emails: ([Faker::Internet.email]) }) }
    Sidekiq::Testing.fake! do
      put(:update, params: construct_params({ id: announcement_update.id }, params)[:params])
      assert_response(200)
      job = Sidekiq::Queues.jobs_by_queue['schedule'].last
      expect('enque_job').to(eq(job['args'].first['method']))
      expect('send_announcement_email').to(eq(job['args'].first.dig('webhook_params', 'to_invoke')))
    end
  end
  it 'announcement create when ember enable' do
    stub_private_api
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    group_id = add_requester_group(@account).id
    department_id = create_itil_department.id
    additional_emails = [Faker::Internet.email, Faker::Internet.email]
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'grouped_visibility', department_ids: ([department_id]), group_ids: ([group_id]), body_html: body_html, additional_emails: additional_emails }) }
    post(:create, params: construct_params({ version: 'private' }, params)[:params])
    assert_response(200)
    announcement_from_db = @account.itil_announcements.find_by(title: title)
    response = parse_response(@response.body)
    expect(announcement_from_db.posts.first.body).to(eq(response['announcement']['body']))
    expect(announcement_from_db.user.name).to(eq(response['user']['name']))
    expect(response['announcement']).to match_json_expression(Itil::AnnouncementBlueprint.render_as_json(announcement_from_db, view: :private_api, is_read: true))
    expect(group_id).to(eq(response['announcement']['group_ids'][0]))
    expect(department_id).to(eq(response['announcement']['department_ids'][0]))
    expect(additional_emails).to(eq(response['announcement']['additional_emails']))
    expect(params[:announcement][:body_html]).to(eq(announcement_from_db.posts.first.body_html))
    stub_public_api
  end
  it 'announcement create when ember enable with global visibility' do
    stub_private_api
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html }) }
    post(:create, params: construct_params({ version: 'private' }, params)[:params])
    assert_response(200)
    announcement_from_db = @account.itil_announcements.find_by(title: title)
    response = parse_response(@response.body)
    expect(announcement_from_db.posts.first.body).to(eq(response['announcement']['body']))
    expect(announcement_from_db.user.name).to(eq(response['user']['name']))
    expect(response['announcement']).to match_json_expression(Itil::AnnouncementBlueprint.render_as_json(announcement_from_db, view: :private_api, is_read: true))
    expect(params[:announcement][:body_html]).to(eq(announcement_from_db.posts.first.body_html))
    stub_public_api
  end
  it 'announcement index when ember enable' do
    stub_private_api
    20.times { generate_announcement_with_grouped_visibility('all') }
    get(:index, params: controller_params(per_page: (CUSTOM_PER_PAGE), page: (CUSTOM_PAGE_NUMBER), state: 'all', include: 'user,department,group', version: 'private')[:params])
    announcements = @account.itil_announcements.order('planned_start_date DESC').limit(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page] + 1)
    assert_response(200)
    response = parse_response(@response.body)
    expect(CUSTOM_PER_PAGE).to(eq(response['announcements'].size))
    expect(announcements[(CUSTOM_PER_PAGE * (CUSTOM_PAGE_NUMBER - 1))].posts.first.body).to(eq(response['announcements'].first['body']))
    expect(announcements[((CUSTOM_PER_PAGE * CUSTOM_PAGE_NUMBER) - 1)].posts.first.body).to(eq(response['announcements'].last['body']))
    expect(@account.itil_announcements.size).to(eq(response['meta']['total_items']))
    stub_public_api
  end
  it 'announcement index with invalid include when ember enable' do
    stub_private_api
    generate_announcement_with_grouped_visibility('all')
    get(:index, params: controller_params(per_page: (CUSTOM_PER_PAGE), page: (CUSTOM_PAGE_NUMBER), state: 'all', include: 'ticket,assets', version: 'private')[:params])
    assert_response(400)
    match_json([bad_request_error_pattern('include', :not_included, list: 'user, department, group, agent_group', code: :invalid_value)])
    stub_public_api
  end
  it 'announcement show when ember enable' do
    stub_private_api
    announcement = generate_announcement_with_grouped_visibility('all')
    get(:show, params: controller_params(id: announcement.id, version: 'private')[:params])
    announcement_from_db = @account.itil_announcements.find_by(id: announcement.id)
    assert_response(200)
    response = parse_response(@response.body)
    expect(announcement_from_db.posts.first.body).to(eq(response['announcement']['body']))
    expect(announcement_from_db.user.name).to(eq(response['user']['name']))
    expect(announcement_from_db.departments.first.name).to(eq(response['departments'][0]['name']))
    expect(announcement_from_db.requester_groups.first.name).to(eq(response['groups'][0]['name']))
    expect(response['announcement']).to match_json_expression(Itil::AnnouncementBlueprint.render_as_json(announcement_from_db, view: :private_api, is_read: true))
    stub_public_api
  end
  it 'announcement update when ember enable' do
    stub_private_api
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 45.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    announcement_update = generate_announcement_with_grouped_visibility('scheduled')
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html }) }
    put(:update, params: construct_params({ id: announcement_update.id }, params)[:params])
    assert_response(200)
    response = parse_response(@response.body)
    announcement = announcement_update.reload
    expect(announcement).to(be_instance_of(Itil::Announcement))
    expect(announcement.user.name).to(eq(response['user']['name']))
    expect(params[:announcement][:body_html]).to(eq(announcement.posts.first.body_html))
    stub_public_api
  end
  it 'announcement update without group and departments when ember enable' do
    stub_private_api
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 45.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    announcement_update = generate_announcement_with_grouped_visibility('scheduled')
    params = { announcement: ({ title: title, visible_from: start_date, visible_till: end_date, visibility: 'grouped_visibility', body_html: body_html }) }
    put(:update, params: construct_params({ id: announcement_update.id }, params)[:params])
    assert_response(400)
    response_data = parse_response(response.body).deep_symbolize_keys
    expect('At least 1 group or department must be present').to(eq(response_data[:errors][0][:message]))
    stub_public_api
  end
  it 'announcement create without group and departments when ember enable' do
    stub_private_api
    title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
    body_html = Faker::Lorem.paragraph
    start_date = (Time.now.utc + 5.minutes).iso8601
    end_date = (Time.now.utc + 1.day).iso8601
    params = { announcement: ({ title: title, body_html: body_html, visible_from: start_date, visible_till: end_date, visibility: 'grouped_visibility', group_ids: ([]), department_ids: ([]) }) }
    post(:create, params: construct_params({}, params)[:params])
    assert_response(400)
    response_data = parse_response(response.body).deep_symbolize_keys
    expect('At least 1 group or department must be present').to(eq(response_data[:errors][0][:message]))
    stub_public_api
  end

  context 'when the account mode is msp', account_mode: :msp do
    let(:params) { { announcement: announcement_params } }
    let(:announcement) { announcement_with_active_default_client_workspace('scheduled', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
    let(:agent_group) { create_group(@account) }

    describe '#index' do
      before do
        announcement
      end

      it 'returns all announcements' do
        get(:index, params: controller_params[:params])
        expect(response).to have_http_status(:ok)
        expect(parsed_response['announcements'].size).to eq(1)
      end

      context 'when a valid workspace_id is provided' do
        it 'returns announcements specific to that workspace' do
          get(:index, params: controller_params(workspace_id: workspace_id)[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['announcements'].size).to eq(1)
          expect(parsed_response['announcements'].first['workspace_id']).to eq(workspace_id)
        end
      end

      context 'when workspace_id is nil' do
        it 'returns all announcements' do
          get(:index, params: controller_params(workspace_id: nil)[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['announcements'].size).to eq(1)
        end
      end

      context 'when an invalid workspace_id is provided' do
        it 'returns an empty announcements list' do
          get(:index, params: controller_params(workspace_id: Faker::Number.number.to_i)[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['announcements']).to be_empty
        end
      end

      context 'when a primary workspace display_id is provided' do
        it 'returns an empty announcements list' do
          get(:index, params: controller_params(workspace_id: Workspace.primary_workspace.display_id)[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['announcements']).to be_empty
        end
      end
    end

    describe '#create' do
      let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

      it 'should create announcement with valid params' do
        post(:create, params: construct_params({}, params)[:params])
        expect(response).to have_http_status(:ok)
        expect(parsed_response.size).to eq(1)
        expect(params[:announcement][:title]).to eq(parsed_response['announcement']['title'])
        expect(parsed_response['announcement']['workspace_id']).to eq(workspace_id)
      end

      it 'should return bad_request with workspace_id params' do
        post(:create, params: construct_params({}, announcement: announcement_params(workspace_id: Faker::Number.number.to_i))[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern(:workspace_id, :invalid_field)])
      end

      it 'should return bad_request with slack params' do
        allow_any_instance_of(Account).to(receive(:installed_app_data).with(:service_bot_slack).and_return(true))
        allow_any_instance_of(Post).to(receive(:post_to_yammer).and_return(false))
        login_admin
        invalid_params = params[:announcement].merge(additional_config: { slack: { channel_ids: [Faker::Number.number.to_i, Faker::Number.number.to_i], send_as: @agent.email, enabled: true }})
        post(:create, params: construct_params({}, invalid_params)[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern(:slack, :invalid_field)])
      end

      it 'return announcement with none visibility' do
        valid_params = params[:announcement].merge(visibility: 'none')
        post(:create, params: construct_params({}, valid_params)[:params])
        expect(response).to have_http_status(:ok)
        expect(valid_params[:visibility]).to eq(parsed_response['announcement']['visibility'])
      end

      context 'when visibility is none' do
        context 'for public API' do
          before { stub_public_api }

          context 'with agent groups and visible_workspace_ids' do
            it 'should return validation error' do
              invalid_params = params[:announcement].merge(visibility: 'none', agent_groups: [agent_group.id], visible_to_workspace_ids: [agent_group.workspace_id])
              post(:create, params: construct_params({}, invalid_params)[:params])
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:agent_groups, :present), bad_request_error_pattern(:visible_to_workspace_ids, :present)])
            end
          end
        end

        context 'for private API' do
          before { stub_private_api }

          context 'with agent_group_ids and visible_workspace_ids' do
            it 'should return validation error' do
              invalid_params = params[:announcement].merge(visibility: 'none', agent_group_ids: [agent_group.id], visible_to_workspace_ids: [agent_group.workspace_id])
              post(:create, params: construct_params({}, invalid_params)[:params])
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:agent_group_ids, :present), bad_request_error_pattern(:visible_to_workspace_ids, :present)])
            end
          end
        end
      end

      context 'when visibility is grouped_visibility' do
        context 'for public API' do
          before { stub_public_api }

          context 'with visible_workspace_ids' do
            it 'should create announcement' do
              valid_params = params[:announcement].merge(visibility: 'grouped_visibility', visible_to_workspace_ids: [agent_group.workspace_id])
              post(:create, params: construct_params({}, valid_params)[:params])
              expect(response).to have_http_status(:ok)
              expect(valid_params[:visible_to_workspace_ids]).to eq(parsed_response['announcement']['visible_to_workspace_ids'])
            end
          end

          context 'with agent groups and visible_workspace_ids' do
            it 'should create announcement' do
              valid_params = params[:announcement].merge(visibility: 'grouped_visibility', agent_groups: [agent_group.id], visible_to_workspace_ids: [agent_group.workspace_id])
              post(:create, params: construct_params({}, valid_params)[:params])
              expect(response).to have_http_status(:ok)
              expect(valid_params[:agent_groups]).to eq(parsed_response['announcement']['agent_groups'])
              expect(valid_params[:visible_to_workspace_ids]).to eq(parsed_response['announcement']['visible_to_workspace_ids'])
            end
          end

          context 'with department_ids and visible_workspace_ids' do
            let(:department) { create_itil_department }

            it 'should return validation error' do
              invalid_params = params[:announcement].merge(visibility: 'grouped_visibility', departments: [department.id], visible_to_workspace_ids: [department.workspace_id])
              post(:create, params: construct_params({}, invalid_params)[:params])
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:departments, :invalid_field)])
            end
          end
        end

        context 'for private API' do
          before { stub_private_api }

          context 'with visible_workspace_ids' do
            it 'should create announcement' do
              valid_params = params[:announcement].merge(visibility: 'grouped_visibility', visible_to_workspace_ids: [agent_group.workspace_id])
              post(:create, params: construct_params({}, valid_params)[:params])
              expect(response).to have_http_status(:ok)
              expect(valid_params[:visible_to_workspace_ids]).to eq(parsed_response['announcement']['visible_to_workspace_ids'])
            end
          end

          context 'with agent_group_ids and visible_workspace_ids' do
            it 'should create announcement' do
              valid_params = params[:announcement].merge(visibility: 'grouped_visibility', agent_group_ids: [agent_group.id], visible_to_workspace_ids: [agent_group.workspace_id])
              post(:create, params: construct_params({}, valid_params)[:params])
              expect(response).to have_http_status(:ok)
              expect(valid_params[:agent_groups]).to eq(parsed_response['announcement']['agent_groups'])
              expect(valid_params[:visible_to_workspace_ids]).to eq(parsed_response['announcement']['visible_to_workspace_ids'])
            end
          end

          context 'with department_ids and visible_workspace_ids' do
            let(:department) { create_itil_department }

            it 'should return validation error' do
              invalid_params = params[:announcement].merge(visibility: 'grouped_visibility', department_ids: [department.id], visible_to_workspace_ids: [department.workspace_id])
              post(:create, params: construct_params({}, invalid_params)[:params])
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:department_ids, :invalid_field)])
            end
          end
        end
      end
    end

    describe '#show' do
      it 'return announcement' do
        get(:show, params: construct_params(id: announcement.id)[:params])
        announcement_from_db = @account.itil_announcements.last
        expect(response).to have_http_status(:ok)
        expect(parsed_response['announcement']['body']).to eq(announcement_from_db.posts.first.body)
      end

      it 'return not found for random announcement_id' do
        get(:show, params: construct_params(id: Faker::Number.number.to_i)[:params])
        expect(response).to have_http_status(:not_found)
      end
    end

    describe '#update' do
      context 'for public API' do
        before { stub_public_api }

        it 'should update announcement with valid params' do
          put(:update, params: construct_params({ id: announcement.id }, params)[:params])
          expect(response).to have_http_status(:ok)
          updated_announcement = @account.itil_announcements.find(announcement.id)
          expect(params[:announcement][:body_html]).to eq(updated_announcement.posts.first.body_html)
        end
      end

      context 'for private API' do
        before { stub_private_api }

        it 'should update announcement with valid params' do
          put(:update, params: construct_params({ id: announcement.id }, params)[:params])
          expect(response).to have_http_status(:ok)
          updated_announcement = @account.itil_announcements.find(announcement.id)
          expect(params[:announcement][:body_html]).to eq(updated_announcement.posts.first.body_html)
        end
      end

      it 'should return announcement with none visibility' do
        valid_params = params[:announcement].merge(visibility: 'none')
        put(:update, params: construct_params({ id: announcement.id }, valid_params)[:params])
        expect(response).to have_http_status(:ok)
        expect(valid_params[:visibility]).to eq(parsed_response['announcement']['visibility'])
      end

      it 'should return bad_request with workspace_id params' do
        put(:update, params: construct_params({ id: announcement.id }, announcement: announcement_params(workspace_id: Faker::Number.number.to_i))[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern(:workspace_id, :invalid_field)])
      end

      it 'should return bad_request with slack params' do
        allow_any_instance_of(Account).to(receive(:installed_app_data).with(:service_bot_slack).and_return(true))
        allow_any_instance_of(Post).to(receive(:post_to_yammer).and_return(false))
        login_admin
        invalid_params = params[:announcement].merge(additional_config: { slack: { channel_ids: [Faker::Number.number.to_i, Faker::Number.number.to_i], send_as: @agent.email, enabled: true }})
        put(:update, params: construct_params({ id: announcement.id }, invalid_params)[:params])
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern(:slack, :invalid_field)])
      end

      context 'when visibility is none' do
        context 'for public API' do
          before { stub_public_api }

          context 'with agent groups and visible_workspace_ids' do
            it 'should return validation error' do
              invalid_params = params[:announcement].merge(visibility: 'none', agent_groups: [agent_group.id], visible_to_workspace_ids: [agent_group.workspace_id])
              put(:update, params: construct_params({ id: announcement.id }, invalid_params)[:params])
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:agent_groups, :present), bad_request_error_pattern(:visible_to_workspace_ids, :present)])
            end
          end
        end

        context 'for private API' do
          before { stub_private_api }

          context 'with agent_group_ids and visible_workspace_ids' do
            it 'should return validation error' do
              invalid_params = params[:announcement].merge(visibility: 'none', agent_group_ids: [agent_group.id], visible_to_workspace_ids: [agent_group.workspace_id])
              put(:update, params: construct_params({ id: announcement.id }, invalid_params)[:params])
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:agent_group_ids, :present), bad_request_error_pattern(:visible_to_workspace_ids, :present)])
            end
          end
        end
      end

      context 'when visibility is grouped_visibility' do
        context 'for public API' do
          before { stub_public_api }

          context 'with visible_workspace_ids' do
            it 'should create announcement' do
              valid_params = params[:announcement].merge(visibility: 'grouped_visibility', visible_to_workspace_ids: [agent_group.workspace_id])
              put(:update, params: construct_params({ id: announcement.id }, valid_params)[:params])
              expect(response).to have_http_status(:ok)
              expect(valid_params[:visible_to_workspace_ids]).to eq(parsed_response['announcement']['visible_to_workspace_ids'])
            end
          end

          context 'with agent groups and visible_workspace_ids' do
            it 'should create announcement' do
              valid_params = params[:announcement].merge(visibility: 'grouped_visibility', agent_groups: [agent_group.id], visible_to_workspace_ids: [agent_group.workspace_id])
              put(:update, params: construct_params({ id: announcement.id }, valid_params)[:params])
              expect(response).to have_http_status(:ok)
              expect(valid_params[:agent_groups]).to eq(parsed_response['announcement']['agent_groups'])
              expect(valid_params[:visible_to_workspace_ids]).to eq(parsed_response['announcement']['visible_to_workspace_ids'])
            end
          end

          context 'with department_ids and visible_workspace_ids' do
            let(:department) { create_itil_department }

            it 'should return validation error' do
              invalid_params = params[:announcement].merge(visibility: 'grouped_visibility', departments: [department.id], visible_to_workspace_ids: [department.workspace_id])
              put(:update, params: construct_params({ id: announcement.id }, invalid_params)[:params])
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:departments, :invalid_field)])
            end
          end

          context 'with invalid visible_workspace_ids' do
            it 'should return validation error' do
              invalid_workspace_id = Faker::Number.number.to_i
              invalid_params = params[:announcement].merge(visibility: 'grouped_visibility', visible_to_workspace_ids: [invalid_workspace_id])
              put(:update, params: construct_params({ id: announcement.id }, invalid_params)[:params])
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:visible_to_workspace_ids, :invalid_client_id, invalid_client_ids: invalid_workspace_id, code: :invalid_workspace_id)])
            end
          end
        end

        context 'for private API' do
          before { stub_private_api }

          context 'with visible_workspace_ids' do
            it 'should create announcement' do
              valid_params = params[:announcement].merge(visibility: 'grouped_visibility', visible_to_workspace_ids: [agent_group.workspace_id])
              put(:update, params: construct_params({ id: announcement.id }, valid_params)[:params])
              expect(response).to have_http_status(:ok)
              expect(valid_params[:visible_to_workspace_ids]).to eq(parsed_response['announcement']['visible_to_workspace_ids'])
            end
          end

          context 'with agent_group_ids and visible_workspace_ids' do
            it 'should create announcement' do
              valid_params = params[:announcement].merge(visibility: 'grouped_visibility', agent_group_ids: [agent_group.id], visible_to_workspace_ids: [agent_group.workspace_id])
              put(:update, params: construct_params({ id: announcement.id }, valid_params)[:params])
              expect(response).to have_http_status(:ok)
              expect(valid_params[:agent_groups]).to eq(parsed_response['announcement']['agent_groups'])
              expect(valid_params[:visible_to_workspace_ids]).to eq(parsed_response['announcement']['visible_to_workspace_ids'])
            end
          end

          context 'with department_ids and visible_workspace_ids' do
            let(:department) { create_itil_department }

            it 'should return validation error' do
              invalid_params = params[:announcement].merge(visibility: 'grouped_visibility', department_ids: [department.id], visible_to_workspace_ids: [department.workspace_id])
              put(:update, params: construct_params({ id: announcement.id }, invalid_params)[:params])
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern(:department_ids, :invalid_field)])
            end
          end
        end
      end
    end

    describe '#partner_migration' do
      it('should create application with created_at') do
        request.headers[::ApplicationConcern::MIGRATION_HEADER] = PARTNER_MIGRATION_CONFIG[:hdm_token]
        created_at = 2.days.ago.to_datetime
        title = "#{Faker::Lorem.words(number: 1).join}-#{Time.now.to_i}"
        body_html = Faker::Lorem.paragraph
        start_date = (Time.now.utc + 5.minutes).iso8601
        end_date = (Time.now.utc + 1.day).iso8601
        params = { announcement: ({ title: title, created_at: created_at, visible_from: start_date, visible_till: end_date, visibility: 'everyone', body_html: body_html }) }
        post(:create, params: construct_params({}, params)[:params])
        assert_response(200)
        announcement = @account.itil_announcements.reload.find_by(title: title)
        expect(params[:announcement][:body_html]).to(eq(announcement.posts.first.body_html))
        expect(announcement.created_at.to_i).to eql(created_at.to_i)
      end
      it('should not create application with created_at') do
        created_at = 2.days.ago.to_datetime
        params = { announcement: ({ title: 'title', created_at: created_at, visible_from: (Time.now.utc + 5.minutes).iso8601, visible_till: (Time.now.utc + 1.day).iso8601, visibility: 'everyone', body_html: Faker::Lorem.paragraph }) }
        post(:create, params: construct_params({}, params)[:params])
        assert_response(400)
        expect(@account.itil_announcements.reload.find_by(title: 'title')).to be_nil
      end
    end

    describe '#destroy' do
      it 'announcement destroy' do
        announcement
        delete(:destroy, params: construct_params(id: announcement.id)[:params])
        expect(response).to have_http_status(:no_content)
        deleted_announcement = @account.itil_announcements.find_by(id: announcement.id)
        expect(deleted_announcement).to be_nil
      end

      it 'return not found for random announcement_id' do
        delete(:destroy, params: construct_params(id: Faker::Number.number.to_i)[:params])
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when msp_client_acl is enabled' do
      before do
        @account.enable_msp_client_acl!
      end

      after do
        @account.clear_msp_client_acl!
      end

      let(:role) { create_role(privilege_list: [privilege]) }
      let(:privilege) { 'helpdesk_actions' }
      let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      let(:client) { create_client }
      let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
      let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
      let(:ticket) { create_ticket({workspace_id: client.display_id}) }
      let(:note) { create_note(user_id: user.id, ticket_id: ticket.id, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'], incoming: true) }
      let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }
      let(:group_id) { nil }
      let(:workspace_info) { [] }
      before do
        login_as(user)
      end

      describe '#create' do
        let(:privilege) { 'create_announcements' }

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end

          it 'creates an announcement' do
            post(:create, params: construct_params({}, params)[:params])
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when user has access to both specific client and all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
            ]
          end

          it 'creates an announcement' do
            post(:create, params: construct_params({}, params)[:params])
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when user has access to a different client' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
            ]
          end

          it 'renders access denied' do
            post(:create, params: construct_params({}, params)[:params])
            expect(response).to have_http_status(:forbidden)
            expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
          end
        end
      end

      describe '#show' do
        let(:announcement) { announcement_with_active_default_client_workspace('scheduled', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end

          it 'shows an announcement' do
            get(:show, params: construct_params(id: announcement.id)[:params])
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when user has access to both specific client and all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
            ]
          end

          it 'shows an announcement' do
            get(:show, params: construct_params(id: announcement.id)[:params])
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when user has access to a different client' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
            ]
          end

          it 'shows an announcement' do
            get(:show, params: construct_params(id: announcement.id)[:params])
            expect(response).to have_http_status(:ok)
          end
        end
      end

      describe '#index' do
        let!(:announcement) { announcement_with_active_default_client_workspace('scheduled', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end

          it 'returns all announcements' do
            get(:index, params: controller_params[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['announcements'].size).to eq(1)
          end
        end

        context 'when user has access to both specific client and all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
            ]
          end

          it 'returns all announcements' do
            get(:index, params: controller_params[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['announcements'].size).to eq(1)
          end
        end

        context 'when user has access to a different client' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
            ]
          end

          it 'returns all announcements' do
            get(:index, params: controller_params[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['announcements'].size).to eq(1)
          end
        end
      end

      describe '#destroy' do
        let(:privilege) { 'delete_announcements' }
        let(:announcement) { announcement_with_active_default_client_workspace('scheduled', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end

          it 'destroys an announcement' do
            delete(:destroy, params: construct_params(id: announcement.id)[:params])
            expect(response).to have_http_status(:no_content)
          end
        end

        context 'when user has access to both specific client and all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
            ]
          end

          it 'destroys an announcement' do
            delete(:destroy, params: construct_params(id: announcement.id)[:params])
            expect(response).to have_http_status(:no_content)
          end
        end

        context 'when user has access to a different client' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
            ]
          end

          it 'renders access denied' do
            delete(:destroy, params: construct_params(id: announcement.id)[:params])
            expect(response).to have_http_status(:forbidden)
            expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
          end
        end
      end

      describe '#update' do
        let(:privilege) { 'edit_announcements' }
        let(:announcement) { announcement_with_active_default_client_workspace('scheduled', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end

          it 'updates an announcement' do
            put(:update, params: construct_params(id: announcement.id)[:params])
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when user has access to both specific client and all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
            ]
          end

          it 'updates an announcement' do
            put(:update, params: construct_params(id: announcement.id)[:params])
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when user has access to a different client' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
            ]
          end

          it 'renders access denied' do
            put(:update, params: construct_params(id: announcement.id)[:params])
            expect(response).to have_http_status(:forbidden)
            expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
          end
        end
      end
    end
  end

  private

  def wrap_cname(params = {})
    params
  end
end
