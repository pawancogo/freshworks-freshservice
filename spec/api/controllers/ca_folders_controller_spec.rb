require 'spec_helper'
require_relative("../../../spec/spec_helper")
RSpec.describe CaFoldersController, type: :controller, v2_controller: true do
  include CannedResponsesHelper
  include WorkspacesHelper
  before do
    setup
  end
  def wrap_cname(params)
    params
  end
  before_all do
    @account.reload
  end
  it "show ca folder" do
    response = create_response(get_ca_params)
    folder = response.folder
    get(:show, controller_params(:id => folder.id))
    assert_response(200)
    result = parse_response(@response.body)
    expect((result["canned_response_folder"]["name"] == folder.name)).to be_truthy
  end
  it "show ca folder no response" do
    folder = create_cr_folder(:name => Faker::Lorem.words(number: 10).join(" "))
    get(:show, controller_params(:id => folder.id))
    assert_response(404)
  end
  it "show ca folder responses" do
    response = create_response(get_ca_params)
    folder = response.folder
    get(:canned_responses, controller_params(:id => folder.id))
    assert_response(200)
  end
  it "canned response folders index" do
    get(:index, controller_params)
    assert_response(200)
  end
  it "folder autocomplete with public endpoint" do
    stub_public_api
    get(:autocomplete, controller_params(:q => "Test"))
    assert_response(403)
  end
  it "folder autocomplete with empty folder name" do
    stub_private_api
    get(:autocomplete, controller_params(:q => ""))
    assert_response(200)
    result = parse_response(response.body).symbolize_keys
    expect(result[:canned_response_folders]).to(eq([]))
  end
  it "folder autocomplete with random folder name" do
    stub_private_api
    get(:autocomplete, controller_params(:q => Faker::Lorem.words(number: 5).join(" ")))
    assert_response(200)
    result = parse_response(response.body).symbolize_keys
    expect(result[:canned_response_folders]).to(eq([]))
  end
  it "folder autocomplete" do
    stub_private_api
    name = Faker::Lorem.words(number: 5).join(" ")
    f1 = create_cr_folder(:name => ("#{name} - #{Time.now}"))
    f2 = create_cr_folder(:name => ("#{name} - #{Time.now}"))
    create_response(:title => ("title - #{Time.now}"), :content_html => ("content - #{Time.now}"), :folder_id => f1.id, :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
    create_response(:title => ("title - #{Time.now}"), :content_html => ("content - #{Time.now}"), :folder_id => f1.id, :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
    create_response(:title => ("title - #{Time.now}"), :content_html => ("content - #{Time.now}"), :folder_id => f2.id, :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
    get(:autocomplete, controller_params(:q => ("#{name}")))
    assert_response(200)
    results = parse_response(response.body).deep_symbolize_keys
    expected_results = [{ :id => f1.id, :name => f1.name, :responses_count => f1.canned_responses.count }, { :id => f2.id, :name => f2.name, :responses_count => f2.canned_responses.count }]
    expect(results[:canned_response_folders]).to(eq(expected_results))
  end
  it "folder autocomplete with esm" do
    begin
      (stub_private_api

      name = Faker::Lorem.words(number: 5).join(" ")
      f2 = create_cr_folder(:name => ("#{name} - #{Time.zone.now}"))
      f2.workspace_id = Workspace.primary_workspace.display_id
      f2.save!
      create_response(:title => ("title - #{Time.zone.now}"), :content_html => ("content - #{Time.zone.now}"), :folder_id => f2.id, :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
      get(:autocomplete, controller_params(:q => ("#{name}")))
      assert_response(200))
    ensure

    end
  end
  it "canned response folders index esm" do
    begin
      (
      get(:index, controller_params)
      assert_response(200))
    ensure

    end
  end
  it "canned response folders without access index esm" do
    begin
      stub_private_api

      allow_any_instance_of(User).to(receive(:user_workspaces_exclude_global).and_return([]))
      get(:index, controller_params)
      assert_response(200)
    ensure

    end
  end
  it "should get canned responses based on folder id" do
    stub_private_api
    name = Faker::Lorem.words(number: 5).join(" ")
    f = create_cr_folder(:name => ("#{name} - #{Time.now}"))
    cr1 = create_response(:title => ("title - #{Time.now}"), :content_html => ("content - #{Time.now}"), :folder_id => f.id, :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
    cr2 = create_response(:title => ("title - #{Time.now}"), :content_html => ("content - #{Time.now}"), :folder_id => f.id, :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
    get(:canned_responses, controller_params(:id => f.id, :insert_to_ticket => true))
    assert_response(200)
    results = parse_response(response.body).deep_symbolize_keys
    expected_results = { canned_responses: ([{ id: cr1.id, title: cr1.title, folder_id: cr1.folder_id, has_validation_errors: false, workspace_id: 2}, { id: cr2.id, title: cr2.title, folder_id: cr2.folder_id, has_validation_errors: false, workspace_id: 2 }]), meta: ({ editable_ids: ([cr1.id, cr2.id]) }) }
    expect(results).to(eq(expected_results))
  end
  it 'should canned response folders index esm without workspace_id' do
    begin
      stub_public_api

      name = Faker::Lorem.words(number: 5).join(' ')
      primary_ws = @account.workspaces.primary_workspace
      allow_any_instance_of(User).to(receive(:user_workspaces_exclude_global).and_return([primary_ws]))
      folder = create_cr_folder({ name: "#{name} - #{Time.zone.now}", workspace_id: primary_ws.display_id })
      create_response({ title: "title - #{Time.zone.now}", content_html: "content - #{Time.zone.now}", folder_id: folder.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] })
      get :index, params: controller_params[:params]
      assert_response(200)
    ensure

    end
  end
  it 'folder autocomplete should return folders from respective workspace when passed with workspace_id query param' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    stub_private_api
    name = Faker::Lorem.words(number: 5).join(' ')
    f1 = create_cr_folder(name: ("#{name} - #{Time.zone.now}"))
    create_response(title: ("title - #{Time.zone.now}"), content_html: ("content - #{Time.zone.now}"), folder_id: f1.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
    get :autocomplete, params: controller_params(q: ("#{name}"), workspace_id: "#{f1.workspace_id}")[:params]
    assert_response(200)
    results = parse_response(response.body).deep_symbolize_keys
    expected_results = [{ id: f1.id, name: f1.name, responses_count: f1.canned_responses.count, workspace_id: f1.workspace.id, workspace_name: f1.workspace.name }]
    expect(results[:canned_response_folders]).to(eq(expected_results))
  end
  it 'folder autocomplete should return folders from accessible workspace when workspace_id query param is not present' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    stub_private_api
    name = Faker::Lorem.words(number: 5).join(' ')
    f1 = create_cr_folder(name: ("#{name} - #{Time.zone.now}"))
    create_response(title: ("title - #{Time.zone.now}"), content_html: ("content - #{Time.zone.now}"), folder_id: f1.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
    get :autocomplete, params: controller_params(q: ("#{name}"))[:params]
    assert_response(200)
    results = parse_response(response.body).deep_symbolize_keys
    expected_results = [{ id: f1.id, name: f1.name, responses_count: f1.canned_responses.count, workspace_id: f1.workspace.id, workspace_name: f1.workspace.name }]
    expect(results[:canned_response_folders]).to(eq(expected_results))
  end
  it 'folder index should return folders from all accessible workspace when workspace_id query param not present' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    stub_private_api

    name = Faker::Lorem.words(number: 5).join(' ')
    workspace = @account.workspaces.primary_workspace
    f1 = create_cr_folder(name: ("#{name} - #{Time.zone.now}"), workspace_id: workspace.id)
    create_response(title: ("title1 - #{Time.zone.now}"), content_html: ("content1 - #{Time.zone.now}"), folder_id: f1.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])

    get :index, params: controller_params[:params]
    assert_response(200)

    results = parse_response(response.body).deep_symbolize_keys
    returned_folder_ids = results[:canned_response_folders].map { |folder| folder[:id] }

    expect(returned_folder_ids).to include(f1.id)
  end
  it 'folder index should return folders from respective workspace when passed with workspace_id query param and exclude folders from other workspaces' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    stub_private_api

    name1 = Faker::Lorem.words(number: 5).join(' ')
    workspace1 = @account.workspaces.primary_workspace
    f1 = create_cr_folder(name: ("#{name1} - #{Time.zone.now}"), workspace_id: workspace1.id)
    create_response(title: ("title1 - #{Time.zone.now}"), content_html: ("content1 - #{Time.zone.now}"), folder_id: f1.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])

    name2 = Faker::Lorem.words(number: 5).join(' ')
    workspace2 = create_workspace
    f2 = create_cr_folder(name: ("#{name2} - #{Time.zone.now}"), workspace_id: workspace2.id)
    create_response(title: ("title2 - #{Time.zone.now}"), content_html: ("content2 - #{Time.zone.now}"), folder_id: f2.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])

    get :index, params: controller_params(workspace_id: workspace1.id.to_s)[:params]
    assert_response(200)

    results = parse_response(response.body).deep_symbolize_keys
    returned_folder_ids = results[:canned_response_folders].map { |folder| folder[:id] }

    expect(returned_folder_ids).to include(f1.id)
    expect(returned_folder_ids).not_to include(f2.id)
  end
  it 'folder public index API should return folders from primary workspace when workspace_id query param not present' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    stub_public_api

    name = Faker::Lorem.words(number: 5).join(' ')
    f1 = create_cr_folder(name: ("#{name} - #{Time.zone.now}"), workspace_id: Workspace.primary_workspace_display_id)
    create_response(title: ("title1 - #{Time.zone.now}"), content_html: ("content1 - #{Time.zone.now}"), folder_id: f1.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], workspace_id: f1.workspace_id)

    name2 = Faker::Lorem.words(number: 5).join(' ')
    test_workspace = create_workspace(primary: false)
    f2 = create_cr_folder(name: ("#{name2} - #{Time.zone.now}"), workspace_id: test_workspace.id)
    create_response(title: ("title2 - #{Time.zone.now}"), content_html: ("content2 - #{Time.zone.now}"), folder_id: f2.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], workspace_id: f2.workspace_id)

    get :index, params: controller_params[:params]
    assert_response(200)

    results = parse_response(response.body).deep_symbolize_keys
    returned_folder_ids = results[:canned_response_folders].map { |folder| folder[:id] }

    expect(returned_folder_ids).to include(f1.id)
    expect(returned_folder_ids).not_to include(f2.id)
  end

  context 'MSP scenarios', account_mode: :msp do
    before(:each) do
      create_cr_folder({ name: 'CR Folder', is_default: true})
    end

    it 'folder public index API should return folders from global workspace when workspace_id query param not present' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      stub_public_api

      name1 = Faker::Lorem.words(number: 5).join(' ')
      # Global canned response folder
      f1 = create_cr_folder(name: ("#{name1} - #{Time.zone.now}"), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      create_response(title: ("title1 - #{Time.zone.now}"), content_html: ("content1 - #{Time.zone.now}"), folder_id: f1.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], workspace_id: f1.workspace_id)

      name2 = Faker::Lorem.words(number: 5).join(' ')
      test_workspace = create_workspace(primary: false)
      # Local canned response folder
      f2 = create_cr_folder(name: ("#{name2} - #{Time.zone.now}"), workspace_id: test_workspace.id)
      create_response(title: ("title2 - #{Time.zone.now}"), content_html: ("content2 - #{Time.zone.now}"), folder_id: f2.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], workspace_id: f2.workspace_id)

      get :index, params: controller_params[:params]
      assert_response(200)

      results = parse_response(response.body).deep_symbolize_keys
      returned_folder_ids = results[:canned_response_folders].map { |folder| folder[:id] }

      expect(returned_folder_ids).to include(f1.id)
      expect(returned_folder_ids).not_to include(f2.id)
    end
  end
end
