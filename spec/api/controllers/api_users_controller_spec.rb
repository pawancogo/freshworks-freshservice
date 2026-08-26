# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')
RSpec.describe ApiUsersController, type: :controller, v2_controller: true do
  include WorkspaceHelper
  include UsersHelper
  include Catalog::ItemHelper
  include NoteHelper
  include DocumentGeneratorHelper
  include EntityHelpers

  before do
    setup

  end

  def build_attachment(type, content = '')
    tmpdir = Dir.mktmpdir
    File.open(File.join(tmpdir, type), 'w+') { |f| f.write(content) }
    file = fixture_file_upload("#{tmpdir}/#{type}", 'text/plain', :binary)
    @attachment = @account.attachments.build({content: file})
    @attachment.content_file_size = Faker::Number.number(digits: 3)
    @attachment.skip_virus_detection = true
    @attachment.save
  end

  it "workspaces account without feature" do
    account = Account.current
    test_user = account.agents.first.user
    get(:workspaces, construct_params(:id => test_user.id))
    assert_response(200)
  end
  it "profile image no blank with profile image" do
    test_user = Account.current.users.first
    if test_user.avatar.blank? then
      test_user.update!(:avatar_attributes => ({ :content => fixture_file_upload("image33kb.jpg", "image/jpg") }))
      test_user.reload
    end
    api_hash = Digest::MD5.hexdigest("actor_id:#{test_user.id}")
    get(:profile_image_no_blank, construct_params(:id => test_user.id, :hashval => api_hash))
    expect(200).to(eq(response.status.to_i))
  end
  it "profile image no blank without profile image" do
    test_user = Account.current.users.first
    if test_user.avatar.present? then
      test_user.avatar.destroy
      test_user.reload
    end
    api_hash = Digest::MD5.hexdigest("actor_id:#{test_user.id}")
    get(:profile_image_no_blank, construct_params(:id => test_user.id, :hashval => api_hash))
    expect(200).to(eq(response.status.to_i))
    expect('{"image_url":""}').to(eq(response.body))
  end
  it "profile image no blank without proper auth hash" do
    test_user = Account.current.users.first
    if test_user.avatar.blank? then
      test_user.update!(:avatar_attributes => ({ :content => fixture_file_upload("image33kb.jpg", "image/jpg") }))
      test_user.reload
    end
    api_hash = "dummy hash"
    get(:profile_image_no_blank, construct_params(:id => test_user.id, :hashval => api_hash))
    expect(200).to(eq(response.status.to_i))
    expect('{"image_url":""}').to(eq(response.body))
  end
  it "fetch the profile image as assumed agent" do
    begin
      sd_agent_role = @account.roles.find_by(name: 'IT Agent')
      test_agent = add_test_agent(@account, { role: sd_agent_role.id, user_roles_attributes: ([{ role_id: sd_agent_role.id, scope: 0 }])})
      session[:original_user] = @agent.id
      session[:assumed_user] = test_agent.id
      test_user = Account.current.users.first
      api_hash = Digest::MD5.hexdigest("actor_id:#{test_user.id}")
      stub_private_api
      get(:profile_image_no_blank, construct_params(:id => test_user.id, :hashval => api_hash))
      expect(200).to(eq(response.status.to_i))
    ensure
      (Account.reset_current
      stub_public_api
      session.delete(:original_user)
      session.delete(:assumed_user))
    end
  end

  # rubocop:disable Rails/HttpPositionalArguments
  it 'access denied if original user not have privilege to assume agent while fetch the profile image' do
    begin
      it_agent_role = @account.roles.find_by(name: 'IT Agent')
      test_agent = add_test_agent(@account, { role: it_agent_role.id, user_roles_attributes: ([{ role_id: it_agent_role.id, scope: 0 }])})
      session[:original_user] = test_agent.id
      session[:assumed_user] = @agent.id
      test_user = Account.current.users.first
      api_hash = Digest::MD5.hexdigest("actor_id:#{test_user.id}")
      stub_private_api
      get(:profile_image_no_blank, construct_params(id: test_user.id, hashval: api_hash))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    ensure
      Account.reset_current
      stub_public_api
      session.delete(:original_user)
      session.delete(:assumed_user)
    end
  end

  it 'access denied if original user try to assume another account admin while fetch the profile image' do
    begin
      it_agent_role = @account.roles.find_by(name: 'Account Admin')
      test_agent = add_test_agent(@account, { role: it_agent_role.id, user_roles_attributes: ([{ role_id: it_agent_role.id, scope: 0 }])})
      session[:original_user] = test_agent.id
      session[:assumed_user] = @agent.id
      test_user = Account.current.users.first
      api_hash = Digest::MD5.hexdigest("actor_id:#{test_user.id}")
      stub_private_api
      get(:profile_image_no_blank, construct_params(id: test_user.id, hashval: api_hash))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    ensure
      Account.reset_current
      stub_public_api
      session.delete(:original_user)
      session.delete(:assumed_user)
    end
  end
  # rubocop:enable Rails/HttpPositionalArguments

  it 'fetch requester info' do
    test_user = Account.current.users.first
    stub_private_api
    get(:show, controller_params(:id => test_user.id))
    stub_public_api
    assert_response(200)
    expect(JSON.parse(response.body)).to match_json_expression JSON.parse(UserBlueprint.render(test_user, :view => :private_show, :root => :user))
  end
  it "fetch invalid requester" do
    stub_private_api
    get(:show, controller_params(:id => -1))
    stub_public_api
    assert_response(404)
  end
  it "fetch reporting manager info" do
    begin
      (test_agent = add_test_agent(@account)
      test_rm = add_test_agent(@account)
      if test_agent.reporting_manager.blank? then
        test_agent.update!(:reporting_manager_id => test_rm.id)
        test_agent.reload
      end
      stub_private_api
      get(:reporting_manager, construct_params(:id => test_agent.id))
      json = { :id => test_rm.id, :name => test_rm.name, :email => test_rm.email }
      match_json(json))
    ensure
      stub_public_api
    end
  end
  it "workspaces for agent with no workspaces" do
    begin
      test_user = add_test_agent(@account, :role => (@account.roles.find_by(:name => "Admin")&.id)).make_current
      get(:workspaces, construct_params(:id => test_user.id))
      assert_response(200)
    end
  end
  it "workspaces for agent with workspaces" do
    begin
      test_user = add_test_agent(@account, :role => (@account.roles.find_by(:name => "Admin")&.id)).make_current
      get(:workspaces, construct_params(:id => test_user.id))
      assert_response(200)
      response_data = JSON.parse(response.body)
      expect(response_data["workspaces"].count).to be_truthy
    end
  end
  it "cache methods" do
    begin
      test_user = add_test_agent(@account, role: (@account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)&.id)).make_current
      update_workspace_privileges_state
      @account.workspaces.create(:name => "Archived workspace", :account_id => @account.id, :state => Workspace::WORKSPACE_STATE[:archived], :template_type => Workspace::TEMPLATE_TYPE[:hr])
      expect(test_user.privileged_workspace_from_cache).to_not(be_nil)
      expect(test_user.workspace_privileges_from_cache).to_not(be_nil)
    end
  end
  it 'cache methods after reload' do
    begin
      test_user = add_test_agent(@account, role: (@account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)&.id)).make_current
      update_workspace_privileges_state
      @account.workspaces.create(name: 'Archived workspace', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:archived], template_type: Workspace::TEMPLATE_TYPE[:hr])
      allow(Sidekiq).to receive(:server?).and_return(true)
      expect(test_user.privileged_workspace_from_cache).to_not(be_nil)
      expect(test_user.workspace_privileges_from_cache).to_not(be_nil)
    end
  end
  it "cache methods workspace" do
    begin
      test_user = add_test_agent(@account, role: (@account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)&.id)).make_current
      update_workspace_privileges_state
      @account.workspaces.create(:name => "Archived workspace", :account_id => @account.id, :state => Workspace::WORKSPACE_STATE[:archived], :template_type => Workspace::TEMPLATE_TYPE[:hr])
      @account.workspaces.create(:name => "Regular workspace", :account_id => @account.id, :state => Workspace::WORKSPACE_STATE[:active], :template_type => Workspace::TEMPLATE_TYPE[:it])
      @account.workspaces.create(:name => "Regular workspace", :account_id => @account.id, :state => Workspace::WORKSPACE_STATE[:draft], :template_type => Workspace::TEMPLATE_TYPE[:legal])
      @account.workspaces_from_cache
      @account.workspaces_from_cache_by_display_ids
      expect(test_user.privileged_workspace_from_cache).to_not(be_nil)
      expect(test_user.workspace_privileges_from_cache).to_not(be_nil)
    end
  end

  context 'workspace banner' do
    it 'workspaces for requester' do
      begin
        user = add_new_user(@account).make_current
        put :workspace_banner, params: construct_params(id: user.id, email: user.email, banner_defaults: ({ isDraftWSModalShown: true }))[:params]
        assert_response(200)
      end
    end
    it 'workspace banner invalid user' do
      begin
        put :workspace_banner, params: construct_params(id: rand((1000..9000)))[:params]
        assert_response(404)
      ensure
      end
    end
    it 'renders 404 if user update service returns nil user' do
      begin
        user = add_new_user(@account).make_current
        allow(UserUpdateService).to receive(:new).and_return(double(call: nil, user: nil))
        put :workspace_banner, params: construct_params(id: user.id, email: user.email, banner_defaults: ({ isDraftWSModalShown: true }))[:params]
        assert_response(404)
      ensure
      end
    end
  end

  context 'journey banner' do
    it 'journey for requester' do
      begin
        user = add_new_user(@account).make_current
        put :user_banner, params: construct_params(id: user.id, email: user.email, banner_defaults: ({ isAdminBannerVisited: true }))[:params]
        assert_response(200)
      end
    end
    it 'journey banner invalid user' do
      begin
        put :user_banner, params: construct_params(id: rand((1000..9000)))[:params]
        assert_response(404)
      ensure
      end
    end
    it 'renders 404 if user update service returns nil user' do
      begin
        user = add_new_user(@account).make_current
        allow(UserUpdateService).to receive(:new).and_return(double(call: nil, user: nil))
        put :user_banner, params: construct_params(id: user.id, email: user.email, banner_defaults: ({ isAdminBannerVisited: true }))[:params]
        assert_response(404)
      ensure
      end
    end
  end

  context 'when user have proper privilege' do

    before do
      @category = create_service_category
      @service_item = create_service_item(@category.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:document])
      @primary_ws = Workspace.primary_workspace
      test_role = create_role(privilege_list: %w[manage_tickets edit_note])
      ws_info = {workspace_info: [{ workspace_id: @primary_ws.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }], role: test_role.id}
      @test_agent = add_test_esm_agent(@account, ws_info)
      log_in(@test_agent)
      @service_request = create_service_request({requester_id: @test_agent.id, workspace_id: @primary_ws.display_id})
      build_attachment 'test.docx'
      @ticket_note = create_note({source: @service_request.source,
                         ticket_id: @service_request.id,
                         user_id: @test_agent.id})
      @requested_item = create_catalog_requested_item(@service_request.id, @service_item.id, 1)
      build_doc_template({attachment: true})
      @document_temp = @document
      @catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @requested_item.id, note_id: @ticket_note.id, template_id: @document_temp.id, user_id: @test_agent.id, active: true)
      @catalog_requested_doc&.save
    end

    after do
      @category&.destroy
      @service_item&.destroy
      @requested_item&.destroy
      @test_agent&.destroy
      @document_temp&.destroy
      @catalog_requested_doc&.destroy
    end

    it 'should be return requested documents response for valid user' do
      allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      allow_any_instance_of(ApiUsersController).to receive(:current_user).and_return(@test_agent)
      get :requested_documents, params: construct_params({id: @test_agent.id})[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      (parsed_response['requested_documents'][0]['service_request']['display_id']).should be_eql(@service_request.display_id)
      (parsed_response['requested_documents'][0]['service_request']['subject']).should be_eql(@service_request.subject)
      (parsed_response['requested_documents'][0]['service_request']['human_display_id']).should be_eql(@service_request.human_display_id)
    end

    it 'should be return requested documents nil response for valid user' do
      test_role = create_role(privilege_list: %w[edit_note])
      ws_info = {workspace_info: [{ workspace_id: @primary_ws.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }], role: test_role.id}
      test_agent = add_test_esm_agent(@account, ws_info)
      log_in(test_agent)
      allow_any_instance_of(ApiUsersController).to receive(:current_user).and_return(test_agent)
      allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      get :requested_documents, params: construct_params({id: test_agent.id})[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['requested_documents']).to be_empty
    end

    it 'should be return forbidden response for Invalid User' do
      allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      agent_new = add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)
      get :requested_documents, params: construct_params({id: agent_new.id})[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should return only published requested documents' do
      requested_document_note = create_note({source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'], ticket_id: @service_request.id, user_id: @test_agent.id})
      build_attachment 'test.docx'
      requested_document_note.attachments << @attachment
      requested_document_note.save
      @catalog_requested_doc.update(note_id: requested_document_note.id)
      allow_any_instance_of(ApiUsersController).to receive(:current_user).and_return(@test_agent)
      get :requested_documents, params: construct_params({id: @test_agent.id})[:params]
      requested_document = parsed_response['requested_documents'].detect { |req_doc| req_doc['id'].eql?(@catalog_requested_doc.id) }
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(requested_document['attachment']).to be_present
    end

  end

  it 'fetches the user list for given user ids' do
    stub_private_api
    user_ids = []
    users_array = []
    2.times do |i|
      user = account.all_users[i]
      user_ids << user.id
      users_array << user
    end
    sorted_users = users_array.sort_by { |user| user.id }
    get(:index, params: controller_params(id: user_ids.join(','))[:params])
    assert_response 200
    actual_response = parse_response(response.body)
    expected_response = generate_user_index_pattern(sorted_users)
    assert_equal expected_response, actual_response
  end

  describe 'GET #workspaces' do
    let(:account) { Account.current }
    let(:test_user) { account.agents.first.user }
    let(:workspace1) { Account.current.workspaces.create(name:'it', display_id: 1, workspace_logo: nil) }
    let(:workspace2) { Account.current.workspaces.create(name:'Test 2', display_id: 2, workspace_logo: nil) }
    let(:workspaces) { Workspace.where(id: [workspace1.id, workspace2.id]) }

    before do
      allow(User).to receive(:current).and_return(test_user)
      allow(User).to receive(:user_workspaces_exclude_global).with(:view_admin).and_return(workspaces)
    end

    it 'returns a successful response' do
      get(:workspaces, params: construct_params(id: test_user.id)[:params])
      expect(response).to have_http_status(:ok)
    end

    # it 'returns 404 in msp mode with no result as default will be excluded', account_mode: :msp do
    #   get(:workspaces, params: construct_params(id: test_user.id)[:params])
    #   expect(response).to have_http_status(404)
    # end

    it 'returns a successful response in msp mode', account_mode: :msp do
      Workspace.create(name:'Test 1', display_id:5, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      get(:workspaces, params: construct_params(id: test_user.id)[:params])
      expect(response).to have_http_status(:ok)
    end

    it 'renders the correct JSON response' do
      get(:workspaces, params: construct_params(id: test_user.id)[:params])
      expect(response).to have_http_status(:ok)
      json_response = JSON.parse(response.body)
      expect(json_response['workspaces']).to be_present
      expect(json_response['meta']).to have_key('total_items')
      expect(json_response['meta']).to have_key('total_pages')
      expect(json_response['meta']).to have_key('current_page')
    end

    it 'returns result if workspaces are matching with query term' do
      get(:workspaces, params: controller_params(id: test_user.id, q: ('it'))[:params])
      expect(response).to have_http_status(:ok)
    end

    it 'returns 200 if no workspaces are not matching with query term' do
      get(:workspaces, params: controller_params(id: test_user.id, q: ('not found'))[:params])
      expect(response).to have_http_status(:ok)
      response_data = JSON.parse(response.body)
      expect(response_data['workspaces']).to be_empty
    end

    it 'returns favourite workspace at top in result with matching query term' do
      wks1 = Workspace.create(name:'Test 1', display_id:3, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      wks2 = Workspace.create(name: 'Test 2', display_id:4, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      wks3 = Workspace.create(name: 'Test 3', display_id:5, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      items = Workspace.where(display_id: [wks1.display_id, wks2.display_id, wks3.display_id])
      allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).with(:view_admin).and_return(items)
      ApiUsersController.any_instance.stub(:current_user).and_return(test_user)
      # check for favourite workspace at top when wks1.display_id is favourite
      test_user.starred_workspaces = [wks1.display_id]
      test_user.save
      get(:workspaces, params: controller_params(id: test_user.id, q: ('Test'))[:params])
      expect(response).to have_http_status(:ok)
      response_data = JSON.parse(response.body)
      expect(response_data['workspaces'].first['id']).to eq(wks1.display_id)

      # check for favourite workspace at top when wks3.display_id is favourite
      test_user.starred_workspaces = [wks3.display_id]
      test_user.save
      get(:workspaces, params: controller_params(id: test_user.id, q: ('Test'))[:params])
      expect(response).to have_http_status(:ok)
      response_data = JSON.parse(response.body)
      expect(response_data['workspaces'].first['id']).to eq(wks3.display_id)

    end

    # it 'returns favourite workspace at top in result with matching query term in msp', account_mode: :msp do
    #   wks1 = Workspace.create(name:'Test 1', display_id:3, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
    #   wks2 = Workspace.create(name: 'Test 2', display_id:4, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
    #   wks3 = Workspace.create(name: 'Test 3', display_id:5, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
    #   items = Workspace.where(display_id: [wks1.display_id, wks2.display_id, wks3.display_id])
    #   allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).with(:view_admin).and_return(items)
    #   ApiUsersController.any_instance.stub(:current_user).and_return(test_user)
    #   allow_any_instance_of(Account).to receive(:msp_workspace_favourite?).and_return(true)
    #   # check for favourite workspace at top when wks1.display_id is favourite
    #   test_user.starred_workspaces = [wks1.display_id]
    #   test_user.save
    #   get(:workspaces, params: controller_params(id: test_user.id, q: ('Test'))[:params])
    #   expect(response).to have_http_status(:ok)
    #   response_data = JSON.parse(response.body)
    #   expect(response_data['workspaces'].first['id']).to eq(wks1.display_id)
    #
    #   # check for favourite workspace at top when wks3.display_id is favourite
    #   test_user.starred_workspaces = [wks3.display_id]
    #   test_user.save
    #   get(:workspaces, params: controller_params(id: test_user.id, q: ('Test'))[:params])
    #   expect(response).to have_http_status(:ok)
    #   response_data = JSON.parse(response.body)
    #   expect(response_data['workspaces'].first['id']).to eq(wks3.display_id)
    #
    # end

    it 'returns last update workspace at bottom in result with matching query term' do
      wks1 = Workspace.create(name:'Test 1', display_id:3, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      wks2 = Workspace.create(name: 'Test 2', display_id:4, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      wks3 = Workspace.create(name: 'Test 3', display_id:5, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      items = Workspace.where(display_id: [wks1.display_id, wks2.display_id, wks3.display_id])
      allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).with(:view_admin).and_return(items)
      ApiUsersController.any_instance.stub(:current_user).and_return(test_user)
      test_user.starred_workspaces = []
      test_user.save
      get(:workspaces, params: controller_params(id: test_user.id, q: ('Test'))[:params])
      expect(response).to have_http_status(:ok)
      response_data = JSON.parse(response.body)
      expect(response_data['workspaces'].first['id']).to eq(wks1.display_id)

    end

    it 'returns last update workspace at top in result with matching query term', account_mode: :msp do
      wks1 = Workspace.create(name:'Test 1', display_id:3, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      wks2 = Workspace.create(name: 'Test 2', display_id:4, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      wks3 = Workspace.create(name: 'Test 3', display_id:5, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      wks3.update_columns(created_at: 1.second.from_now, updated_at: 1.second.from_now) # ensure wks3 is unambiguously latest for created_at desc ordering
      items = Workspace.where(display_id: [wks1.display_id, wks2.display_id, wks3.display_id])
      allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).with(:view_admin).and_return(items)
      ApiUsersController.any_instance.stub(:current_user).and_return(test_user)
      test_user.starred_workspaces = []
      test_user.save
      get(:workspaces, params: controller_params(id: test_user.id, q: ('Test'))[:params])
      expect(response).to have_http_status(:ok)
      response_data = JSON.parse(response.body)
      expect(response_data['workspaces'].first['id']).to eq(wks3.display_id)
    end

    it 'when pagination return nil', account_mode: :msp do
      wks1 = Workspace.create(name:'Test 1', display_id:3, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      wks2 = Workspace.create(name: 'Test 2', display_id:4, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      wks3 = Workspace.create(name: 'Test 3', display_id:5, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      items = Workspace.where(display_id: [wks1.display_id, wks2.display_id, wks3.display_id])
      allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).with(:view_admin).and_return(items)
      ApiUsersController.any_instance.stub(:current_user).and_return(test_user)
      test_user.starred_workspaces = []
      test_user.save
      allow(items).to receive(:paginate).and_return(nil)
      get(:workspaces, params: controller_params(id: test_user.id, q: ('Test'))[:params])
      expect(response).to have_http_status(:ok)
    end

    it 'renders WorkspaceBlueprint JSON when @items are present' do
      wks1 = Workspace.create(name:'Test 1', display_id:3, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      wks2 = Workspace.create(name: 'Test 2', display_id:4, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      wks3 = Workspace.create(name: 'Test 3', display_id:5, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      items = Workspace.where(display_id: [wks1.display_id, wks2.display_id, wks3.display_id])
      allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).with(:view_admin).and_return(items)
      expect(WorkspaceBlueprint).to receive(:render_as_hash).with(
        kind_of(ActiveRecord::Relation),
        hash_including(view: :private_api, root: 'workspaces', meta: kind_of(ListMetaBuilder))
      ).and_call_original

      get(:workspaces, params: construct_params(id: test_user.id)[:params])

      expect(response).to have_http_status(:ok)
      expect(assigns(:json_response)).to be_present
    end

  end

  describe 'GET #entities' do
    let(:test_user) { @account.agents.first.user }

    def fetch_entities(page:, per_page:, q: nil)
      params = { id: test_user.id, page: page, per_page: per_page }
      params[:q] = q if q
      with_private_api_stub do
        get(:entities, params: controller_params(params)[:params])
      end
    end

    context 'when multi_entity_ui is disabled' do
      before { @account.clear_multi_entity_ui! }

      after { @account.enable_multi_entity_ui! }

      it 'returns forbidden for the user entities index', testID: 'TC-61821976' do
        fetch_entities(page: 1, per_page: 30)
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when multi_entity_ui is enabled' do
      before { @account.enable_multi_entity_ui! }

      let!(:primary_entity) { Entity::Entity.primary_entity }
      let(:primary_entity_name_query_token) { primary_entity.name }

      it 'returns paginated entities when q is omitted', testID: 'TC-61821929' do
        fetch_entities(page: 1, per_page: 30)
        expect(response).to have_http_status(:ok)
        expect(parsed_response).to have_key('entities')
        entity_ids = parsed_response['entities'].map { |entity| entity['id'] }
        expect(entity_ids).to include(primary_entity.display_id)
      end

      it 'returns 200 when q filters entities by name substring' do
        fetch_entities(page: 1, per_page: 30, q: primary_entity_name_query_token)
        expect(response).to have_http_status(:ok)
        expect(parsed_response).to have_key('entities')
        entity_ids = parsed_response['entities'].map { |entity| entity['id'] }
        expect(entity_ids).to include(primary_entity.display_id)
      end

      it 'orders primary first then display_id descending', testID: 'TC-61821932' do
        fetch_entities(page: 1, per_page: 50)
        expect(response).to have_http_status(:ok)
        entities = parsed_response['entities']
        expect(entities).to be_a(Array)
        expect(entities.first['id']).to eq(primary_entity.display_id) if entities.many?
      end

      context 'with newly created entities' do
        let(:entity_name_a) { "#{Faker::Commerce.department.parameterize(separator: '_')}_#{Faker::Alphanumeric.alphanumeric(number: 10)}" }
        let(:entity_name_b) { "#{Faker::Commerce.product_name.parameterize(separator: '_')}_#{Faker::Alphanumeric.alphanumeric(number: 10)}" }
        let!(:entity_a) { create_test_entity(name: entity_name_a) }
        let!(:entity_b) { create_test_entity(name: entity_name_b) }

        it 'lists newly created entities on the account-scoped user entities index', testID: 'TC-61823012' do
          fetch_entities(page: 1, per_page: 100)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['entities'].map { |entity| entity['id'] }).to include(
            entity_a.display_id,
            entity_b.display_id
          )
        end
      end

      context 'with pagination across all pages' do
        let(:paginated_entity_name) { "#{Faker::Job.title.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(12)}" }
        let!(:entity) { create_test_entity(name: paginated_entity_name) }

        it 'returns pagination meta on the first page when per_page is 1', testID: 'TC-61823013' do
          fetch_entities(page: 1, per_page: 1)
          expect(response).to have_http_status(:ok)
          meta = parsed_response['meta']
          expect(meta).to include('total_items', 'total_pages', 'current_page')
          expect(meta['total_pages']).to be >= 1
        end

        it 'includes a newly created entity display_id in the listed entities', testID: 'TC-61823013' do
          fetch_entities(page: 1, per_page: 100)
          expect(response).to have_http_status(:ok)
          ids = parsed_response['entities'].map { |e| e['id'] }
          expect(ids).to include(entity.display_id)
          expect(ids.uniq.size).to eq(ids.size)
        end
      end

      context 'when filtering by q' do
        let(:query_token) { Faker::Alphanumeric.alphanumeric(number: 12) }
        let(:entity_name) { "#{Faker::Lorem.word.parameterize}_q_#{query_token}_entity" }
        let!(:entity) { create_test_entity(name: entity_name) }
        let(:nonmatching_entity_query) { "#{Faker::Internet.uuid.delete('-')}zz_nonexistent_#{Faker::Internet.uuid.delete('-')}" }

        it 'filters by q to a newly created entity name' do
          fetch_entities(page: 1, per_page: 50, q: query_token)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['entities'].map { |e| e['name'] }).to include(entity_name)
        end

        it 'returns an empty entities array when q matches no entity' do
          fetch_entities(page: 1, per_page: 50, q: nonmatching_entity_query)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['entities']).to be_empty
        end
      end
    end
  end

  describe 'PUT #star_workspace' do
    let(:account) { Account.current }
    let(:test_user) { account.agents.first.user }
    let(:workspace) { double('Workspace', display_id: 2) }

    before do
      allow_any_instance_of(ApiUsersController).to receive(:current_user).and_return(test_user)
    end

    it 'adds the workspace to the user\'s favourite workspaces' do
      put(:star_workspace, params: construct_params(id: test_user.id, workspace_id: workspace.display_id)[:params])
      expect(response).to have_http_status(:ok)
      expect(test_user.starred_workspaces).to include(workspace.display_id)
    end

    it 'does not add the workspace if it is already starred' do
      test_user.starred_workspaces = [workspace.display_id]
      test_user.save
      put(:star_workspace, params: construct_params(id: test_user.id, workspace_id: workspace.display_id)[:params])
      expect(response).to have_http_status(:ok)
      expect(test_user.starred_workspaces.count(workspace.display_id)).to eq(1)
    end
  end

  describe 'PUT #unstar_workspace' do
    let(:account) { Account.current }
    let(:test_user) { account.agents.first.user }
    let(:workspace) { double('Workspace', display_id: 3) }

    before do
      allow_any_instance_of(ApiUsersController).to receive(:current_user).and_return(test_user)
    end
    it 'removes the workspace from the user\'s favourite workspaces' do
      test_user.starred_workspaces = [workspace.display_id]
      test_user.save
      put(:unstar_workspace, params: construct_params(id: test_user.id, workspace_id: workspace.display_id)[:params])
      expect(response).to have_http_status(:ok)
      expect(test_user.starred_workspaces).not_to include(workspace.display_id)
    end

    it 'does nothing if the workspace is not starred' do
      test_user.starred_workspaces = []
      test_user.save
      put(:unstar_workspace, params: construct_params(id: test_user.id, workspace_id: workspace.display_id)[:params])
      expect(response).to have_http_status(:ok)
      expect(test_user.starred_workspaces).not_to include(workspace.display_id)
    end
  end
  describe '#nudges' do
    context 'when user is eligible for nudges' do
      it 'it fetches User nudges' do
        user = User.first.make_current
        allow_any_instance_of(User).to receive(:eligible_for_nudge?).and_return(true)
        expect_any_instance_of(UserNudges).to receive(:fetch)
        get :nudges, params: construct_params({id: user.id})[:params]
      end
    end
    context 'when user is not eligible for nudges' do
      it 'it returns forbidden' do
        user = User.first.make_current
        expect_any_instance_of(UserNudges).not_to receive(:fetch)
        allow_any_instance_of(User).to receive(:eligible_for_nudge?).and_return(false)
        get :nudges, params: construct_params({id: user.id})[:params]
        expect(response).to have_http_status(403)
      end
    end
  end

  private
  def update_workspace_privileges_state(workspace = Account.current.workspaces.last)
    @account.all_users.where(:helpdesk_agent => 1).each do |user|
      user.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: workspace.display_id}).call
      end
      user.workspace_privileges.create(:workspace_id => workspace.display_id)
    end
    workspace.update(:state => Workspace::WORKSPACE_STATE[:archived])
  end

  def generate_user_index_pattern(users)
    {
      'users' => users.map { |user| user_hash(user) }
    }
  end

  def user_hash(user)
    {
      'deleted' => user.deleted,
      'email' => user.email,
      'forgotten' => user.forgotten?,
      'id' => user.id,
      'mobile' => user.mobile,
      'name' => user.name,
      'phone' => user.phone
    }
  end
end
