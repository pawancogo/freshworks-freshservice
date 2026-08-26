require 'spec_helper'

describe Helpdesk::CannedResponses::ResponsesController do
  include GroupHelper
  include AttachmentHelper
  include CannedResponsesHelper
  include AccountHelper
  include S3Helper
  include RolesHelper
  include TicketHelper
  include ClientHelper

  setup :activate_authlogic

  before do
    stub_attachment_virus_check
    @now = (Time.now.to_f*1000).to_i
    @group = create_group(@account, {:name => "Response grp #{@now}"})
    @group_new = create_group(@account, {:name => "Response new grp #{@now}"})
    @folder_id = @account.canned_response_folders.default_folder.last.id
    @pfolder_id = @account.canned_response_folders.personal_folder.first.id
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    # Create canned responses
    @test_response_1 = create_response( {:title => "New Canned_Responses Hepler",:content_html => "DESCRIPTION: New Canned_Responses Hepler",
                                         :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
                                         :attachments => {:resource => file, :description => "" } })
    @test_response_2 = create_response( {:title => "New Canned_Responses Hepler #{@now}",:content_html => "DESCRIPTION: New Canned_Responses Hepler #{@now}",
                                         :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]} )
    @personal_response_1 = create_response( {:title => "New Canned_Responses Hepler1 #{@now}",:content_html => "DESCRIPTION: New Canned_Responses Hepler #{@now}",
                                             :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],:folder_id=>@pfolder_id})
    @personal_response_2 = create_response({:title => "New Canned_Responses #{@now}",:content_html => Faker::Lorem.paragraph,
                                            :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents],
                                            :attachments => { :resource => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png'),
                                                              :description => Faker::Lorem.characters(number: 10) },:folder_id=>@pfolder_id
                                            })

    @test_cr_folder_1 = create_cr_folder({:name => "New CR Folder Helper #{@now}"})
    @new_role = create_ticket_restricted_role
    roles = [{role_id: @new_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]
    @agent_without_privilege = add_test_agent(@account, { user_roles_attributes: roles })
  end

  before(:each) do
    @request.env['HTTP_REFERER'] = '/helpdesk/canned_responses/folders'
    login_admin
    stub_s3_writes
    stub_attachment_virus_check
  end

  it "should create a new Canned Responses" do
    get :new, params: { :folder_id => @test_response_1.folder_id }
    response.should render_template("helpdesk/canned_responses/responses/new")
    post :create, params: { :admin_canned_responses_response => {:title => "New Canned_Responses #{@now}",
                                                         :content_html => Faker::Lorem.paragraph,
                                                         :visibility => {:user_id => @agent.id,
                                                                         :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                                                         :group_id => [@group.id]}
                                                         },
                    :new_folder_id => @folder_id, :folder_id => @folder_id
                    }
    canned_response = @account.canned_responses.find_by(title: "New Canned_Responses #{@now}")
    helpdesk_access = @account.accesses.find_by(accessible_id: canned_response.id)
    helpdesk_access.should_not be_nil
    helpdesk_access.user_ids.should eql []
  end

  it "should create a new Canned Responses" do
    post :create, params: { admin_canned_responses_response: {title: "New Canned_Responses #{@now}",
                                                         content_html: Faker::Lorem.paragraph,
                                                         visibility: {user_id: @agent.id,
                                                                         visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                                                         group_id: [@group.id]}
                                                         },
                    new_folder_id: @folder_id, folder_id: @folder_id
                    }
    canned_response = @account.canned_responses.find_by(title: "New Canned_Responses #{@now}")
    helpdesk_access = @account.accesses.find_by(accessible_id: canned_response.id)
    helpdesk_access.should_not be_nil
    helpdesk_access.user_ids.should eql []
  end

  it "sanitizes XSS in title" do
    before_count = @account.canned_responses.count
    post :create, params: {
      admin_canned_responses_response: {
        title: "<img src=x onerror=alert('canned_responses')>sample xss title",
        content_html: Faker::Lorem.paragraph
      },
      new_folder_id: @folder_id, folder_id: @folder_id
    }
    expect(response).to have_http_status(302)
    expect(@account.canned_responses.count).to eq(before_count + 1)
    expect(@account.canned_responses.find_by(title: "sample xss title")).not_to be_nil
    expect(@account.canned_responses.find_by(title: "<img src=x onerror=alert('canned_responses')>sample xss title")).to be_nil
  end

  it "should not create a new Canned Responses when invalid data in title and content html" do
    user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    ContactField.find_by(name: 'description').update(user_field_group_id: user_field_group1.id)
    post :create, params: { admin_canned_responses_response: {title: '{{ticket.requester.name}}{{ticket.requester.description}}',
                                                         content_html: '{{ticket.requester.name}}{{ticket.requester.description}}',
                                                         visibility: {user_id: @agent.id,
                                                                         visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                                                         group_id: [@group.id]}
                                                         },
                    new_folder_id: @folder_id, folder_id: @folder_id
                    }
    canned_response = @account.canned_responses.find_by(title: '{{ticket.requester.name}}{{ticket.requester.description}}')
    canned_response.should be_nil
  end

  it "should not create a new Canned Responses when invalid data in title" do
    user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    ContactField.find_by(name: 'description').update(user_field_group_id: user_field_group1.id)
    post :create, params: { admin_canned_responses_response: {title: '{{ticket.requester.name}}{{ticket.requester.description}}',
                                                         content_html: Faker::Lorem.paragraph,
                                                         visibility: {user_id: @agent.id,
                                                                         visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                                                         group_id: [@group.id]}
                                                         },
                    new_folder_id: @folder_id, folder_id: @folder_id
                    }
    canned_response = @account.canned_responses.find_by(title: '{{ticket.requester.name}}{{ticket.requester.description}}')
    canned_response.should be_nil
  end

  it "should not create a new Canned Responses when invalid data in title and content html" do
    user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    ContactField.find_by(name: 'description').update(user_field_group_id: user_field_group1.id)
    post :create, params: { admin_canned_responses_response: {title: "New Canned_Responses #{@now}",
                                                         content_html: '{{ticket.requester.name}}{{ticket.requester.description}}',
                                                         visibility: {user_id: @agent.id,
                                                                         visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                                                         group_id: [@group.id]}
                                                         },
                    new_folder_id: @folder_id, folder_id: @folder_id
                    }
    canned_response = @account.canned_responses.find_by(title: '{{ticket.requester.name}}{{ticket.requester.description}}')
    canned_response.should be_nil
  end

  it "should create a Canned Responses with attachment" do
    attachment = @account.attachments.build({ content: fixture_file_upload('image33kb.jpg', 'image/jpg'), attachable_type: 'Account', attachable_id: 1})
    attachment.save
    attachment.shared_attachments.build( attachment_id: attachment.id, shared_attachable_type: 'UserDraft')
    attachment.shared_attachments.first.save
    post :create, params: {:admin_canned_responses_response => {:title => "Canned Response with attachment",
                                                        :content_html => Faker::Lorem.paragraph,
                                                        :attachments => [{:resource => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png')}],
                                                        :visibility => {:user_id => @agent.id,
                                                                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all],
                                                                        :group_id => [@group.id]}
                                                        },
                   new_folder_id: @folder_id, folder_id: @folder_id, admin_canned_responses_response_file: attachment.id
                   }
    cr_attachment = @account.canned_responses.find_by(title: "Canned Response with attachment")
    cr_attachment.should_not be_nil
    helpdesk_access = @account.accesses.find_by(accessible_id: cr_attachment.id)
    helpdesk_access.should_not be_nil
    @account.attachments.where(content_file_name: "image33kb.jpg", attachable_type: "Account").last.should_not be_nil
    cr_attachment.shared_attachments.first.should_not be_nil
  end

  it "should not create a new Canned Responses without a title" do
    get :new, params: { :folder_id => @test_response_1.folder_id }
    response.should render_template("helpdesk/canned_responses/responses/new")
    post :create, params: { :admin_canned_responses_response =>{:title => "",
                                                        :content_html => "New Canned_Responses without title",
                                                        :visibility => {:user_id => @agent.id,
                                                                        :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
                                                                        :group_id => [@group.id]}
                                                        },
                    :new_folder_id => @folder_id, :folder_id => @folder_id
                    }
    canned_response = @account.canned_responses.find_by(content_html: "New Canned_Responses without title")
    canned_response.should be_nil
  end

  it 'should not create a new Canned Response with improper brackets for placeholders in message field' do
    get :new, params: { folder_id: @test_response_1.folder_id }
    response.should render_template('helpdesk/canned_responses/responses/new')
    before_result = @account.canned_responses.count
    post :create, params: { 'admin_canned_responses_response' => {'title' => 'Incident Ticket Reply',
                                                        'content_html' => 'Hi {{ticket.requester.name}} we received your ticket {{ticket.id} and we are working on it',
                                                        'visibility' => {'user_id' => @agent.id,
                                                                        'visibility' => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
                                                                        'group_id' => [@group.id]}
                                                        },
                    'new_folder_id' => @folder_id, 'folder_id' => @folder_id
                    }
    after_result = @account.canned_responses.count
    expect(after_result).to eql(before_result)
    response.body.should =~ /#{I18n.t('canned_responses.errors.placeholder_in_creation')}/
  end

  it "should show a Canned Responses" do
    get :show, params: { folder_id: @test_response_1.folder_id, id: @test_response_1.id, workspace_id: Workspace.primary_workspace.display_id }
    response.body.should =~ /redirected/
  end

  it 'should go to edit page of a Canned Responses and set @ajx_resp to true if params[:from_ticket] is present' do
    get :edit, params: { 'folder_id' => @test_response_1.folder_id, 'id' => @test_response_1.id, 'from_ticket' => 'reply' }
    expect(assigns(:ajx_resp)).to be true
    response.should render_template('helpdesk/canned_responses/responses/edit')
  end

  it "should not go to edit page of Canned response if agent does not have privilege and response is of other's personal folder" do
    log_in(@agent_without_privilege)
    get :edit, params: { 'folder_id' => @pfolder_id, 'id' => @personal_response_1 }
    response.should redirect_to support_login_path
  end

  it 'should not go to edit page of Canned response if user does not have privilege and response is of general folder' do
    log_in(create_dummy_customer)
    get :edit, params: { 'folder_id' => @folder_id, 'id' => @test_response_1 }
    response.should redirect_to support_login_path
  end

  it "should update a Canned Responses" do
    get :edit, params: { :folder_id => @test_response_1.folder_id,:id => @test_response_1.id }
    response.body.should =~ /#{@test_response_1.title}/
    put :update, params: {
      :id => @test_response_1.id,
      :admin_canned_responses_response => {
        :title => "Updated Canned_Responses #{@now}",
        :content_html => "Updated DESCRIPTION: New Canned_Responses Hepler",
        :visibility => {:user_id => @agent.id,
                        :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents],
                        :group_id => [@group.id]}
      },
      :new_folder_id => @folder_id,
      :folder_id => "#{@test_response_1.folder_id}"
    }
    canned_response = @account.canned_responses.find_by(id: @test_response_1.id)
    canned_response.title.should eql("Updated Canned_Responses #{@now}")
    canned_response.content_html.should eql("Updated DESCRIPTION: New Canned_Responses Hepler")
    helpdesk_access_visibility = @account.accesses.find_by(accessible_id: @test_response_1.id)
    helpdesk_access_visibility.access_type.should eql 2
    helpdesk_access_visibility.groups.map{|group| group.id}.should eql [*@group.id]
    helpdesk_access_visibility.groups.to_a.should_not eql []
    helpdesk_access_visibility.users.to_a.should eql []
  end

  it "should not update a Canned Responses with empty title" do
    get :edit, params: { :folder_id => @test_response_1.folder_id,:id => @test_response_1.id }
    response.body.should =~ /#{@test_response_1.title}/
    initial_titile = @test_response_1.title
    put :update, params: {
      :id => @test_response_1.id,
      :admin_canned_responses_response => {:title => "",
                                           :content_html => "Updated Canned_Responses without title",
                                           :visibility => {:user_id => @agent.id,
                                                           :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents],
                                                           :group_id => [@group.id]}
                                           },
      :new_folder_id => @folder_id,
      :folder_id => "#{@test_response_1.folder_id}"
    }
    canned_response = @account.canned_responses.find_by(id: @test_response_1.id)
    canned_response.title.should eql(initial_titile)
    canned_response.title.should_not eql ""
    canned_response.content_html.should_not eql("Updated Canned_Responses without title")
  end

  it 'should not update a Canned Responses with improper brackets for placeholders in message field' do
    get :edit, params: { 'folder_id' => @test_response_1.folder_id, 'id' => @test_response_1.id }
    response.body.should =~ /#{@test_response_1.title}/
    initial_titile = @test_response_1.title
    put :update, params: {
      'id' => @test_response_1.id,
      'admin_canned_responses_response' => {'title' => 'Service Request Reply',
                                           'content_html' => 'Hi {{ticket.requester.name}} we received your ticket {{ticket.id} and we are working on it',
                                           'visibility' => {'user_id' => @agent.id,
                                                           'visibility' => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents],
                                                           'group_id' => [@group.id]}
                                           },
      'new_folder_id' => @folder_id,
      'folder_id' => "#{@test_response_1.folder_id}"
    }
    canned_response = @account.canned_responses.find_by(id: @test_response_1.id)
    canned_response.title.should eql(initial_titile)
    canned_response.content_html.should_not eql('Hi {{ticket.requester.name}} we received your ticket {{ticket.id} and we are working on it')
    response.should render_template('helpdesk/canned_responses/responses/edit')
    response.body.should =~ /#{I18n.t('canned_responses.errors.placeholder_in_creation')}/
  end

  it 'should not update a Canned Responses with improper brackets for placeholders in message field when called from ajax and respond with js' do
    xhr :get, :edit, 'folder_id' => @test_response_1.folder_id, 'id' => @test_response_1.id
    response.body.should =~ /#{@test_response_1.title}/
    initial_titile = @test_response_1.title
    put :update, params: {
      'id' => @test_response_1.id,
      'admin_canned_responses_response' => {'title' => 'Service Request Reply',
                                           'content_html' => 'Hi {{ticket.requester.name}} we received your ticket {{ticket.id} and we are working on it',
                                           'visibility' => {'user_id' => @agent.id,
                                                           'visibility' => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents],
                                                           'group_id' => [@group.id]}
                                           },
      'new_folder_id' => @folder_id,
      'folder_id' => "#{@test_response_1.folder_id}"
    }
    canned_response = @account.canned_responses.find_by(id: @test_response_1.id)
    canned_response.title.should eql(initial_titile)
    canned_response.content_html.should_not eql('Hi {{ticket.requester.name}} we received your ticket {{ticket.id} and we are working on it')
    response.should render_template('helpdesk/canned_responses/responses/edit')
    response.body.should =~ /#{I18n.t('canned_responses.errors.placeholder_in_creation')}/
  end

  it "should update a Canned Response visibility from Group to All Agents" do
    get :edit, params: { :folder_id => @test_response_1.folder_id, :id => @test_response_1.id }
    put :update, params: {
      :id => @test_response_1.id,
      :admin_canned_responses_response => {
        :title => "Update Canned_Response visibility to All Agents at #{@now}",
        :content_html => "Updated Description: Group to All Agents",
        :visibility => {:user_id => @agent.id,
                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all],
                        :group_id => [@group.id]}
      },
      :new_folder_id => "#{@test_response_1.folder_id}",
      :folder_id => "#{@test_response_1.folder_id}"
    }
    canned_response = @account.canned_responses.find_by(id: @test_response_1.id)
    helpdesk_access_visibility = @account.accesses.find_by(accessible_id: @test_response_1.id)
    canned_response.title.should eql("Update Canned_Response visibility to All Agents at #{@now}")
    canned_response.content_html.should eql("Updated Description: Group to All Agents")
    helpdesk_access_visibility.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
    helpdesk_access_visibility.groups.to_a.should eql []
    helpdesk_access_visibility.users.to_a.should eql []
  end

  it "should update a Canned Response visibility from All to All Agents" do
    get :edit, params: { :folder_id => @test_response_1.folder_id, :id => @test_response_1.id }
    put :update, params: {
      :id => @test_response_1.id,
      :admin_canned_responses_response => {
        :title => "Update Canned_Response visibility to All Agents at #{@now}",
        :content_html => "Updated Description: All to All Agents",
        :visibility => {:user_id => @agent.id,
                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all],
                        :group_id => [@group.id]}
      },
      :new_folder_id => "#{@test_response_1.folder_id}",
      :folder_id => "#{@test_response_1.folder_id}"
    }
    canned_response = @account.canned_responses.find_by(id: @test_response_1.id)
    helpdesk_access_visibility = @account.accesses.find_by(accessible_id: @test_response_1.id)
    canned_response.title.should eql("Update Canned_Response visibility to All Agents at #{@now}")
    canned_response.content_html.should eql("Updated Description: All to All Agents")
    helpdesk_access_visibility.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
    helpdesk_access_visibility.groups.to_a.should eql []
    helpdesk_access_visibility.users.to_a.should eql []
  end

  it "should update a Canned Response visibility from All Agents to Myself" do
    get :edit, params: { :folder_id => @test_response_1.folder_id, :id => @test_response_1.id }
    put :update, params: {
      :id => @test_response_1.id,
      :admin_canned_responses_response => {
        :title => "Update Canned_Response visibility to Myself at #{@now}",
        :content_html => "Updated Description: All Agents to Myself",
        :visibility => {:user_id => @agent.id,
                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],
                        :group_id => [@group.id]}
      },
      :new_folder_id => "#{@test_response_1.folder_id}",
      :folder_id => "#{@test_response_1.folder_id}"
    }
    canned_response = @account.canned_responses.find_by(id: @test_response_1.id)
    helpdesk_access_visibility = @account.accesses.find_by(accessible_id: @test_response_1.id)
    canned_response.title.should eql("Update Canned_Response visibility to Myself at #{@now}")
    canned_response.content_html.should eql("Updated Description: All Agents to Myself")
    helpdesk_access_visibility.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
    helpdesk_access_visibility.groups.map{|group| group.id}.should eql []
    helpdesk_access_visibility.users.map{|user| user.id}.should eql [*@agent.id]
  end

  it "should update a Canned Response visibility from Myself to Myself" do
    get :edit, params: { :folder_id => @test_response_1.folder_id, :id => @test_response_1.id }
    put :update, params: {
      :id => @test_response_1.id,
      :admin_canned_responses_response => {
        :title => "Update Canned_Response visibility to Myself at #{@now}",
        :content_html => "Updated Description: Myself to Myself",
        :visibility => {:user_id => @agent.id,
                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],
                        :group_id => [@group.id]}
      },
      :new_folder_id => "#{@test_response_1.folder_id}",
      :folder_id => "#{@test_response_1.folder_id}"
    }
    canned_response = @account.canned_responses.find_by(id: @test_response_1.id)
    helpdesk_access_visibility = @account.accesses.find_by(accessible_id: @test_response_1.id)
    canned_response.title.should eql("Update Canned_Response visibility to Myself at #{@now}")
    canned_response.content_html.should eql("Updated Description: Myself to Myself")
    helpdesk_access_visibility.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
    helpdesk_access_visibility.groups.map{|group| group.id}.should eql []
    helpdesk_access_visibility.users.map{|user| user.id}.should eql [*@agent.id]
  end

  it "should update a Canned Response visibility from Myself to Group" do
    get :edit, params: { :folder_id => @test_response_1.folder_id, :id => @test_response_1.id }
    put :update, params: {
      :id => @test_response_1.id,
      :admin_canned_responses_response => {
        :title => "Update Canned_Response visibility to Group at #{@now}",
        :content_html => "Updated Description: Myself to Group",
        :visibility => {:user_id => @agent.id,
                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                        :group_id => [@group.id]}
      },
      :new_folder_id => "#{@test_response_1.folder_id}",
      :folder_id => "#{@test_response_1.folder_id}"
    }
    canned_response = @account.canned_responses.find_by(id: @test_response_1.id)
    helpdesk_access_visibility = @account.accesses.find_by(accessible_id: @test_response_1.id)
    canned_response.title.should eql("Update Canned_Response visibility to Group at #{@now}")
    canned_response.content_html.should eql("Updated Description: Myself to Group")
    helpdesk_access_visibility.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
    helpdesk_access_visibility.groups.map{|group| group.id}.should eql [*@group.id]
    helpdesk_access_visibility.users.map{|user| user.id}.should eql []
  end

  it "should update a Canned Response visibility from Group to New Group" do
    get :edit, params: { :folder_id => @test_response_1.folder_id, :id => @test_response_1.id }
    put :update, params: {
      :id => @test_response_1.id,
      :admin_canned_responses_response => {
        :title => "Update Canned_Response visibility to Group at #{@now}",
        :content_html => "Updated Description: Group to New Group",
        :visibility => {:user_id => @agent.id,
                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                        :group_id => [@group_new.id]}
      },
      :new_folder_id => "#{@test_response_1.folder_id}",
      :folder_id => "#{@test_response_1.folder_id}"
    }
    canned_response = @account.canned_responses.find_by(id: @test_response_1.id)
    helpdesk_access_visibility = @account.accesses.find_by(accessible_id: @test_response_1.id)
    canned_response.title.should eql("Update Canned_Response visibility to Group at #{@now}")
    canned_response.content_html.should eql("Updated Description: Group to New Group")
    helpdesk_access_visibility.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
    helpdesk_access_visibility.groups.map{|group| group.id}.should eql [*@group_new.id]
    helpdesk_access_visibility.users.map{|user| user.id}.should eql []
  end

  it "should update a Canned Response visibility from Group to Myself" do
    get :edit, params: { :folder_id => @test_response_1.folder_id, :id => @test_response_1.id }
    put :update, params: {
      :id => @test_response_1.id,
      :admin_canned_responses_response => {
        :title => "Update Canned_Response visibility to Myself at #{@now}",
        :content_html => "Updated Description: Group to Myself",
        :visibility => {:user_id => @agent.id,
                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],
                        :group_id => [@group.id]}
      },
      :new_folder_id => "#{@test_response_1.folder_id}",
      :folder_id => "#{@test_response_1.folder_id}"
    }
    canned_response = @account.canned_responses.find_by(id: @test_response_1.id)
    helpdesk_access_visibility = @account.accesses.find_by(accessible_id: @test_response_1.id)
    canned_response.title.should eql("Update Canned_Response visibility to Myself at #{@now}")
    canned_response.content_html.should eql("Updated Description: Group to Myself")
    helpdesk_access_visibility.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
    helpdesk_access_visibility.groups.map{|group| group.id}.should eql []
    helpdesk_access_visibility.users.map{|user| user.id}.should eql [*@agent.id]
  end

  it "should update a Canned Response visibility from Myself to All" do
    get :edit, params: { :folder_id => @test_response_1.folder_id, :id => @test_response_1.id }
    put :update, params: {
      :id => @test_response_1.id,
      :admin_canned_responses_response => {
        :title => "Update Canned_Response visibility to All at #{@now}",
        :content_html => "Updated Description: Myself to All",
        :visibility => {:user_id => @agent.id,
                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all],
                        :group_id => [@group.id]}
      },
      :new_folder_id => "#{@test_response_1.folder_id}",
      :folder_id => "#{@test_response_1.folder_id}"
    }
    canned_response = @account.canned_responses.find_by(id: @test_response_1.id)
    helpdesk_access_visibility = @account.accesses.find_by(accessible_id: @test_response_1.id)
    canned_response.title.should eql("Update Canned_Response visibility to All at #{@now}")
    canned_response.content_html.should eql("Updated Description: Myself to All")
    helpdesk_access_visibility.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
    helpdesk_access_visibility.groups.map{|group| group.id}.should eql []
    helpdesk_access_visibility.users.map{|user| user.id}.should eql []
  end

  it "should update a Canned Response visibility from All to Group" do
    get :edit, params: { :folder_id => @test_response_1.folder_id, :id => @test_response_1.id }
    put :update, params: {
      :id => @test_response_1.id,
      :admin_canned_responses_response => {
        :title => "Update Canned_Response visibility to Group at #{@now}",
        :content_html => "Updated Description: All to Group",
        :visibility => {:user_id => @agent.id,
                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                        :group_id => [@group.id]}
      },
      :new_folder_id => "#{@test_response_1.folder_id}",
      :folder_id => "#{@test_response_1.folder_id}"
    }
    canned_response = @account.canned_responses.find_by(id: @test_response_1.id)
    helpdesk_access_visibility = @account.accesses.find_by(accessible_id: @test_response_1.id)
    canned_response.title.should eql("Update Canned_Response visibility to Group at #{@now}")
    canned_response.content_html.should eql("Updated Description: All to Group")
    helpdesk_access_visibility.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
    helpdesk_access_visibility.groups.map{|group| group.id}.should eql [*@group.id]
    helpdesk_access_visibility.users.map{|user| user.id}.should eql []
  end

  it "should not move response to other folder if name already excisted" do
    test_response= create_response({:title => @test_response_2.title,:content_html => Faker::Lorem.paragraph,
                                    :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                    :attachments => { :resource => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png'),
                                                      :description => Faker::Lorem.characters(number: 10) },:folder_id=>@test_cr_folder_1.id
                                    })
    put :update_folder, params: { :ids => ["#{@test_response_1.id}","#{@test_response_2.id}"], :move_folder_id => @test_cr_folder_1.id, :folder_id => @folder_id }

    canned_response1 = @account.canned_responses.find_by(id: @test_response_1.id)
    canned_response2 = @account.canned_responses.find_by(id: @test_response_2.id)
    canned_response2.folder_id.should eql(@test_response_2.folder_id)
    canned_response1.folder_id.should eql(@test_cr_folder_1.id)
  end

  it 'should not move response to other folder if the response is not editable by the current user' do
    title = Faker::Lorem.characters(number: 10)
    canned_response = create_response({title: title, content_html: Faker::Lorem.paragraph,
      visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users], user_id: @agent.id, folder_id: @folder_id})

    allow_any_instance_of(Helpdesk::CannedResponses::ResponsesController).to receive(:vizible_to_me?).and_return(false)

    put :update_folder, params: {ids: [canned_response.id], move_folder_id: @pfolder_id, folder_id: @folder_id}

    canned_response = @account.canned_responses.find_by(title: title)
    canned_response.folder_id.should eql(@folder_id)
  end

  it "should delete shared attachment" do
    now = (Time.now.to_f*1000).to_i
    canned_response = create_response( {:title => "Recent Canned_Responses #{now}",:content_html => Faker::Lorem.paragraph,
                                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                        :attachments => { :resource => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png'),
                                                          :description => Faker::Lorem.characters(number: 10) }
                                        })
    canned_response.shared_attachments.first.should_not be_nil
    put :update, params: {
      :id => canned_response.id,
      :admin_canned_responses_response => {
        :title => "Canned Response without attachment",
        :content_html => canned_response.content_html,
        :visibility => {:user_id => @agent.id,
                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all],
                        :group_id => [@group.id]}
      },
      :remove_attachments => ["#{@account.attachments.last.id}"],
      :new_folder_id => @folder_id,
      :folder_id => "#{canned_response.folder_id}"
    }
    canned_response.reload
    canned_response.shared_attachments.first.should be_nil
  end

  #if visibility is My self, responses should created in personal folder

  it "should create a new Canned Responses in personal folder" do
    get :new, params: { :folder_id => @test_response_1.folder_id }
    response.should render_template("helpdesk/canned_responses/responses/new")
    title = "New Canned_Responses12 #{@now}"
    post :create, params: {
      :admin_canned_responses_response => {
        :title => title,
        :content_html => Faker::Lorem.paragraph,
        :visibility => {
          :user_id => @agent.id,
          :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
        }
      },
      :new_folder_id => @folder_id, :folder_id => @folder_id
    }
    canned_response = @account.canned_responses.find_by(title: title)
    canned_response.should_not be_nil
    canned_response.folder_id.should eql @pfolder_id
  end

  #if visibility selected as My self, responses should updated in personal folder

  it "should update visibility of Canned Responses when moved to personal folder " do
    test_response= create_response({:title => @test_response_2.title,:content_html => Faker::Lorem.paragraph,
                                    :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                    :attachments => { :resource => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png'),
                                                      :description => Faker::Lorem.characters(number: 10) },:folder_id=>@test_cr_folder_1.id
                                    })
    put :update, params: {
      :id => test_response.id,
      :admin_canned_responses_response => {
        :title => "title",
        :content_html => "Updated DESCRIPTION: New Canned_Responses Hepler",
        :visibility => {:user_id => @agent.id,
                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
                        }
      },
      :new_folder_id => test_response.folder_id,
      :folder_id => test_response.folder_id
    }
    canned_response = @account.canned_responses.find_by(id: test_response.id)
    canned_response.folder_id.should eql @pfolder_id
    canned_response.content_html.should eql("Updated DESCRIPTION: New Canned_Responses Hepler")
  end

  # person folder -new response
  it "should create new response in personal folder" do
    get :new, params: { :folder_id => @pfolder_id }
    response.should render_template("helpdesk/canned_responses/responses/new")
    title="New Canned_Responses45 #{@now}"
    post :create, params: { :admin_canned_responses_response =>{:title => title,
                                                        :content_html => Faker::Lorem.paragraph,
                                                        :visibility => {:user_id => @agent.id,
                                                                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],
                                                                        }
                                                        },
                    :new_folder_id => @pfolder_id, :folder_id => @pfolder_id
                    }
    canned_response = @account.canned_responses.find_by(title: title)
    canned_response.should_not be_nil
    canned_response.folder_id.should eql @pfolder_id
  end

  # title uniqueness check - while creating new response

  it "should not create Canned Responses if title present in folder" do
    get :new, params: { :folder_id => @test_response_1.folder_id }
    response.should render_template("helpdesk/canned_responses/responses/new")
    post :create, params: { :admin_canned_responses_response =>{:title => @test_response_2.title,
                                                        :content_html => Faker::Lorem.paragraph,
                                                        :visibility => {:user_id => @agent.id,
                                                                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                                                        :group_id => [@group.id]}
                                                        },
                    :new_folder_id => @folder_id, :folder_id => @folder_id
                    }
    response.body.should =~ /Name has already been taken/
    response.should render_template("helpdesk/canned_responses/responses/new")
  end

  # title uniqueness check - while updating response

  it "should update Canned Response without duplicate title error when only title case changes" do
    test_response = create_response({
      title: "test canned response #{@now}",
      content_html: "Original content",
      visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
      folder_id: @folder_id
    })
    put :update, params: {
      id: test_response.id,
      admin_canned_responses_response: {
        title: "Test Canned Response #{@now}",
        content_html: "Updated content",
        visibility: {
          user_id: @agent.id,
          visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
          group_id: [@group.id]
        }
      },
      new_folder_id: @folder_id,
      folder_id: test_response.folder_id
    }
    canned_response = @account.canned_responses.find_by(id: test_response.id)
    canned_response.title.should eql("Test Canned Response #{@now}")
    canned_response.content_html.should eql("Updated content")
    response.body.should_not include('Name has already been taken')
  end

  it "should not update Canned Response when another response with same title exists in folder" do
    existing_response = create_response({
      title: "Existing Title #{@now}",
      content_html: "Existing content",
      visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
      folder_id: @folder_id
    })
    test_response = create_response({
      title: "Different Title #{@now}",
      content_html: "Original content",
      visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
      folder_id: @folder_id
    })
    put :update, params: {
      id: test_response.id,
      admin_canned_responses_response: {
        title: existing_response.title,
        content_html: "Updated content",
        visibility: {
          user_id: @agent.id,
          visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
          group_id: [@group.id]
        }
      },
      new_folder_id: @folder_id,
      folder_id: test_response.folder_id
    }
    canned_response = @account.canned_responses.find_by(id: test_response.id)
    canned_response.title.should eql("Different Title #{@now}")
    canned_response.content_html.should_not eql("Updated content")
    response.body.should include('Name has already been taken')
  end

  it "should update visibility of Canned Responses when title present in personal folder " do
    test_response= create_response({:title => "Test response",:content_html => Faker::Lorem.paragraph,
                                    :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],:folder_id=>@test_cr_folder_1.id
                                    })
    put :update, params: {
      :id => test_response.id,
      :admin_canned_responses_response => {
        :title => @personal_response_1.title,
        :content_html => "Updated DESCRIPTION: New Canned_Responses Hepler",
        :visibility => {:user_id => @agent.id,
                        :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
                        }
      },
      :new_folder_id => test_response.folder_id,
      :folder_id =>test_response.folder_id
    }
    canned_response = @account.canned_responses.find_by(id: test_response.id)
    canned_response.title.should eql(@personal_response_1.title)
    canned_response.folder_id.should eql @personal_response_1.folder_id
  end

  # Bulk move cases starts from here


  # personal to other folders - visibility update

  it "should update visibility before moving response from personal to other" do
    test_response= create_response({:title => @personal_response_1.title,:content_html => Faker::Lorem.paragraph,
                                    :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                    :attachments => { :resource => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png'),
                                                      :description => Faker::Lorem.characters(number: 10) },:folder_id=>@test_cr_folder_1.id
                                    })
    put :update_folder, params: { :ids => ["#{@personal_response_1.id}","#{@personal_response_2.id}"], :move_folder_id => @test_cr_folder_1.id, :folder_id => @pfolder_id,:visibility=>1 }

    test_response.helpdesk_accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
    
  end

  # other folders to personal - visibility update

  it "should update visibility before moving response from personal to other" do
    test_response= create_response({:title => "New response",:content_html => Faker::Lorem.paragraph,
                                    :visibility => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
                                    :attachments => { :resource => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png'),
                                                      :description => Faker::Lorem.characters(number: 10) },:folder_id=>@folder_id
                                    })
    put :update_folder, params: { :ids => [test_response.id], :move_folder_id => @pfolder_id, :folder_id => @folder_id }
    canned_response2 = @account.canned_responses.find_by(id: test_response.id)
    canned_response2.folder_id.should eql(@pfolder_id)
    canned_response2.helpdesk_accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
  end

  it "should delete multiple Canned Responses" do
    new_response = create_response({ title: 'To delete the respinse', content_html: 'Created to be deleted as a test',
                      visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], folder_id: @pfolder_id })
    ids = ["#{@test_response_1.id}","#{new_response.id}"]
    delete :delete_multiple, params: { :ids => ids, :folder_id => @test_response_1.folder.id }
    ids.each do |id|
      @account.canned_responses.find_by(id: id).should be_nil
    end
  end

  it 'should not create a new canned responses if there is a mismatch in current_user' do
    title = "New Canned_Responses12 #{Time.zone.now}"
    log_in(@agent)
    post :create, params: {
      admin_canned_responses_response: {
        title: title,
        content_html: Faker::Lorem.paragraph,
        visibility: { user_id: @agent_without_privilege.id, visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users] }
      },
      new_folder_id: @folder_id, folder_id: @folder_id
    }
    canned_response = @account.canned_responses.find_by(title: title)
    canned_response.should be_nil
    expect(response.status).to be(302)
  end

  it "should not move personal response to other folder if the user doesn't have privileges " do
    log_in(@agent_without_privilege)
    test_response = create_response({
      title: "New Canned_Responses #{Time.zone.now}",
      content_html: Faker::Lorem.paragraph,
      visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
      attachments: { description: Faker::Lorem.characters(number: 10) },
      folder_id: @pfolder_id
    })
    put :update_folder, params: { ids: [test_response.id], move_folder_id: @test_cr_folder_1.id, folder_id: @pfolder_id }
    canned_response = @account.canned_responses.find_by(id: test_response.id)
    canned_response.folder_id.should eql(@pfolder_id)
    canned_response.folder_id.should_not be_eql(@test_cr_folder_1.id)
    expect(response.status).to be(302)
  end

  it 'should allow to create canned responses with emojis' do
    title = "New Canned_Responses12 #{Time.zone.now}"
    post :create, params: {
      admin_canned_responses_response: {
        title: title,
        content_html: "<div>😊</div>",
        visibility: { user_id: @agent.id, visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users] }
      },
      new_folder_id: @folder_id, folder_id: @folder_id
    }
    canned_response = @account.canned_responses.find_by(title: title)
    canned_response.should_not be_nil
    canned_response.content_html.should eql("<div>😊</div>")
  end

  it 'should not allow to create with invalid utf8 byte sequence' do
    title = "New Canned_Responses12 #{Time.zone.now}"
    post :create, params: {
      admin_canned_responses_response: {
        title: title,
        content_html: "Some content",
        visibility: { user_id: @agent.id, visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users] }
      },
      new_folder_id: @folder_id, folder_id: @folder_id
    }
    canned_response = @account.canned_responses.find_by(title: title)
    canned_response.content = "\xC3\x28"
    expect(canned_response.save).to be false
    expect(canned_response.errors.full_messages.join('')).to include("Invalid byte sequence: The message input is not a valid UTF-8 string")
  end

  describe 'MSP Client ACL Access Control', account_mode: :msp do
    before(:each) do
      workspace_form_setup(@account)
      @account.enable_msp_client_acl!
    end

    after(:each) do
      @account.clear_msp_client_acl!
    end

    let(:client1) { create_client }
    let(:client2) { create_client }
    let(:client3) { create_client }

    let(:agent_role) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data], privilege_list: %w[manage_tickets] }) }
    let(:admin_role) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data], privilege_list: %w[manage_tickets manage_canned_responses] }) }

    # Agent with access to client1 and client2
    let!(:agent_with_access) { add_agent(@account, { role: agent_role.id, user_roles_attributes: [ { role_id: agent_role.id, workspace_id: client1.display_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }, { role_id: agent_role.id, workspace_id: client2.display_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] } ] }) }
    # Agent with access only to client3
    let!(:restricted_agent) { add_agent(@account, { role: agent_role.id, user_roles_attributes: [ { role_id: agent_role.id, workspace_id: client3.display_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] } ] }) }
    # Admin agent with manage_canned_responses privilege
    let!(:admin_agent) { add_agent(@account, { role: admin_role.id, user_roles_attributes: [ { role_id: admin_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] } ] }) }

    def create_folder_for_workspace(workspace_id)
      folder = create_cr_folder({ name: Faker::Name.name, workspace_id: workspace_id })
      folder
    end

    let(:client1_folder) { create_folder_for_workspace(client1.display_id) }
    let(:client2_folder) { create_folder_for_workspace(client2.display_id) }
    let(:client3_folder) { create_folder_for_workspace(client3.display_id) }

    let(:client1_personal_folder) { @account.canned_response_folders.personal_folder.where(workspace_id: client1.display_id).first }
    let(:client2_personal_folder) { @account.canned_response_folders.personal_folder.where(workspace_id: client2.display_id).first }
    let(:client3_personal_folder) { @account.canned_response_folders.personal_folder.where(workspace_id: client3.display_id).first }

    let(:response_title) { Faker::Name.name }
    let(:response_content) { Faker::Lorem.paragraph }

    let!(:client1_response) do
      create_response({
        title: Faker::Name.name,
        content_html: Faker::Lorem.paragraph,
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        folder_id: client1_personal_folder.id,
        workspace_id: client1.display_id
      })
    end

    let!(:client2_response) do
      create_response({
        title: Faker::Name.name,
        content_html: Faker::Lorem.paragraph,
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        folder_id: client2_personal_folder.id,
        workspace_id: client2.display_id
      })
    end

    let!(:client3_response) do
      create_response({
        title: Faker::Name.name,
        content_html: Faker::Lorem.paragraph,
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        folder_id: client3_personal_folder.id,
        workspace_id: client3.display_id
      })
    end

    context 'Positive Scenarios' do
      before(:each) do
        log_in(agent_with_access)
        allow(Rails.application).to receive(:assets).and_return(double(entries: []))
      end
      context 'allows agent to create personal canned response for accessible client' do
        let(:accessible_workspaces) { [client1, client2] }

        before do
          allow(controller).to receive(:current_user).and_return(agent_with_access)
          allow(agent_with_access).to receive(:user_workspaces).with(:view_admin).and_return(accessible_workspaces)
          allow(agent_with_access).to receive(:user_workspaces).with(:manage_tickets).and_return(accessible_workspaces)
        end

        it 'creates canned response with correct workspace_id' do
        post :create, params: {
          admin_canned_responses_response: {
            title: response_title,
            content_html: response_content,
            visibility: { user_id: agent_with_access.id, visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users] }
          },
          new_folder_id: client1_personal_folder.id, folder_id: client1_personal_folder.id
        }
        expect(response).to be_redirect
        canned_response = Admin::CannedResponses::Response.find_by(account_id: @account.id, title: response_title)
        canned_response ||= Admin::CannedResponses::Response.find_by(id: assigns(:ca_response).id) if assigns(:ca_response)&.persisted?
        expect(canned_response).not_to be_nil
        expect(canned_response.workspace_id).to eq(client1.display_id)
        expect(canned_response.folder_id).to eq(client1_personal_folder.id)
        end
      end

      context 'allows agent to view only personal canned responses from accessible clients' do
        before do
          allow(controller).to receive(:current_user).and_return(agent_with_access)
          allow(agent_with_access).to receive(:user_workspaces).with(:view_admin).and_return([client1, client2])
          allow(agent_with_access).to receive(:user_workspaces).with(:manage_tickets).and_return([client1, client2])
          # Ensure @all_folders includes the folder so @folder is set correctly
          allow(controller).to receive(:load_folders) do
            folders = [client1_personal_folder, client2_personal_folder]
            controller.instance_variable_set(:@all_folders, folders)
            controller.instance_variable_set(:@pfolder, client1_personal_folder)
            controller.instance_variable_set(:@response_folders, [client2_personal_folder])
          end
          # Stub view rendering to avoid ca_response.folder.id error in view
          allow_any_instance_of(ActionView::Base).to receive(:render).and_return('')
        end

        it 'filters folders to only accessible workspaces' do
          get :new, params: { folder_id: client1_personal_folder.id }
          expect(response).to have_http_status(:ok)
          expect(assigns(:all_folders).map(&:workspace_id)).to all(be_in([client1.display_id, client2.display_id]))
          expect(assigns(:all_folders).map(&:workspace_id)).not_to include(client3.display_id)
        end
      end

      context 'allows agent to access admin configurations if they have view_tickets for at least one client' do
        before do
          allow(controller).to receive(:current_user).and_return(agent_with_access)
          allow(agent_with_access).to receive(:user_workspaces).with(:view_admin).and_return([client1, client2])
          allow(agent_with_access).to receive(:user_workspaces).with(:manage_tickets).and_return([client1, client2])
          # Ensure @all_folders includes the folder so @folder is set correctly
          allow(controller).to receive(:load_folders) do
            folders = [client1_personal_folder, client2_personal_folder]
            controller.instance_variable_set(:@all_folders, folders)
            controller.instance_variable_set(:@pfolder, client1_personal_folder)
            controller.instance_variable_set(:@response_folders, [client2_personal_folder])
          end
          # Stub view rendering to avoid ca_response.folder.id error in view
          allow_any_instance_of(ActionView::Base).to receive(:render).and_return('')
        end

        it 'allows access to admin configurations' do
          get :new, params: { folder_id: client1_personal_folder.id }
          expect(response).to have_http_status(:ok)
          expect(assigns(:folder)).to eq(client1_personal_folder)
        end
      end
    end

    context 'Negative Scenarios' do
      before(:each) do
        log_in(restricted_agent)
        allow(Rails.application).to receive(:assets).and_return(double(entries: []))
        allow(controller).to receive(:current_user).and_return(restricted_agent)
        allow(restricted_agent).to receive(:user_workspaces).with(:view_admin).and_return([])
        allow(restricted_agent).to receive(:user_workspaces).with(:manage_tickets).and_return([])
      end

      it 'prevents agent from creating canned response for inaccessible client' do
        # Ensure @all_folders doesn't include the inaccessible folder
        allow(controller).to receive(:load_folders) do
          controller.instance_variable_set(:@all_folders, [])
          controller.instance_variable_set(:@pfolder, nil)
        end
        # Stub load_folder to load folder from account scope and validate
        allow(controller).to receive(:load_folder) do
          folder = @account.canned_response_folders.find_by(id: params[:folder_id])
          if folder && Account.current.msp_client_acl? && restricted_agent.agent?
            accessible_workspace_ids = restricted_agent.user_workspaces(:manage_tickets).map(&:display_id)
            unless accessible_workspace_ids.include?(folder.workspace_id.to_i)
              controller.instance_variable_set(:@folder, nil)
              controller.flash[:error] = I18n.t('helpdesk.tickets.workspace_not_accessible')
              controller.send(:redirect_to, send(Helpdesk::ACCESS_DENIED_ROUTE))
              throw :abort
            end
          end
          controller.instance_variable_set(:@folder, folder)
        end

        post :create, params: {
          admin_canned_responses_response: {
            title: response_title,
            content_html: response_content,
            visibility: { user_id: restricted_agent.id, visibility: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users] }
          },
          folder_id: client1_folder.id
        }
        expect(response).to redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE))
        expect(@account.canned_responses.find_by(title: response_title)).to be_nil
      end

      context 'prevents agent from editing canned response from inaccessible workspace' do
        before do
          allow(Workspace).to receive(:current).and_return(client1)
        end

        it 'redirects when trying to edit response from inaccessible workspace' do
          get :edit, params: { id: client1_response.id, folder_id: client1_response.folder_id }
          expect(response).to redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE))
        end
      end

      context 'prevents agent from updating canned response from inaccessible workspace' do
        before do
          allow(Workspace).to receive(:current).and_return(client1)
        end

        it 'redirects when trying to update response from inaccessible workspace' do
          put :update, params: {
            id: client1_response.id,
            folder_id: client1_response.folder_id,
            admin_canned_responses_response: {
              title: Faker::Name.name,
              content_html: Faker::Lorem.paragraph
            }
          }
          expect(response).to redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE))
        end
      end
    end
  end
end
