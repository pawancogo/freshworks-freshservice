# frozen_string_literal: true
require 'spec_helper'
require_relative '../../../components/ticket/spec/helpers/ticket/archival_helper.rb'

describe Helpdesk::AttachmentsController do
  include TicketHelper
  include AttachmentHelper
  include ActionView::Helpers::TagHelper
  include ActionView::Helpers::NumberHelper
  include ActionView::Helpers::UrlHelper

  def create_document_template(workspace, attributes = {})
    unique_name = "#{Faker::Lorem.words(number: 3).join(' ')}_#{Time.current.to_i}_#{rand(10000)}"
    default_attrs = {
      'name' => unique_name,
      'description' => Faker::Lorem.paragraph(sentence_count: 3),
      'state' => 1,
      'account_id' => @account.id,
      'workspace_id' => workspace.id,
      'created_at' => Time.current,
      'updated_at' => Time.current,
      'created_by' => User.current&.id || 1,
      'updated_by' => User.current&.id || 1
    }
    attrs = default_attrs.merge(attributes.stringify_keys)
    DocumentTemplate.upsert_all([attrs])
    template = DocumentTemplate.find_by(
      account_id: attrs['account_id'],
      workspace_id: attrs['workspace_id'],
      name: attrs['name']
    )
    template ||= DocumentTemplate.where(name: attrs['name']).first
    template
  end

  def create_requested_document(template_id, user_id, note_id, requested_item_id = nil, attributes = {})
    requested_item_id ||= Catalog::RequestedItem.first&.id || rand(1..10)
    default_attrs = {
      'template_id' => template_id,
      'user_id' => user_id,
      'note_id' => note_id,
      'active' => true,
      'requested_item_id' => requested_item_id,
      'account_id' => Account.current.id,
      'created_at' => Time.current,
      'updated_at' => Time.current
    }
    attrs = default_attrs.merge(attributes.stringify_keys)
    Catalog::RequestedDocument.upsert_all([attrs])
    Catalog::RequestedDocument.find_by(
      template_id: attrs['template_id'],
      user_id: attrs['user_id'],
      note_id: attrs['note_id'],
      account_id: attrs['account_id']
    )
  end

  include NoteHelper
  include S3Helper
  include SolutionsHelper
  include Cmdb::CmdbTestHelper
  include TicketTemplateHelper
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include Itil::ReleaseHelper
  include Cmdb::ProductHelper
  include CannedResponsesHelper
  include WorkspaceHelper
  include Itil::ApprovalHelper
  include RolesHelper
  include UsersHelper
  include Itil::ApiPlanningFieldsHelper
  include Ticket::ArchivalHelper
  include Itil::ApprovalsMicroserviceHelper
  include GroupHelper
  include Catalog::ApiItemsTestHelper
  include(WorkspacesHelper)

  setup :activate_authlogic

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    @test_ticket = create_ticket({
      status: 2,
      attachments: {
        resource: file,
        description: Faker::Lorem.characters(number: 10)
      }
    })

    @ticket_note = create_note({:source => @test_ticket.source,
                               :ticket_id => @test_ticket.id,
                               :body => Faker::Lorem.paragraph,
                               :user_id => @agent.id,
                               })

    @doc_ticket_note = create_note({source: 7,
                               ticket_id: @test_ticket.id,
                               body: Faker::Lorem.paragraph,
                               user_id: @agent.id,
                               })

    @ticket_note.attachments.build(content: file,
                            description: Faker::Lorem.characters(number: 10) ,
                            account_id: @ticket_note.account_id)
    @ticket_note.save_note
    @account.features.attachments_from_cdn&.destroy
    create_primary_email_config if @account.primary_email_config.blank?
    @agents = []
    @round_robin_group = create_group(@account, { name: 'Round Robin group' })
    agent = add_agent(@account, { role_ids: [@account.roles.find_by(name: 'Account Admin')&.id], group_id: @round_robin_group.id })
    @agents.push(agent)
    @module_agent, @module_agent2 = @agents
  end

  before(:each) do
    log_in(@agent)
    stub_attachment_virus_check
    stub_s3_writes
  end

  it "should show an attachment" do
    get :show, params: { :id => @test_ticket.attachments.first.id }
    response.should be_redirect
    response.body.should =~ /X-Amz-Signature/
    response.body.should =~ /attachment.txt/
  end

  it 'should show an attachment' do
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    create_requested_document(1, User.first.id, Helpdesk::Note.first.id)
    att = Account.current.attachments.build(content: file,
                            description: Faker::Lorem.characters(number: 10) ,
                            account_id: @ticket_note.account_id ,
                            attachable_type: Catalog::RequestedDocument,
                            attachable_id: Catalog::RequestedDocument.last.id)
    att.save
    get :show, params: { id: att.id }
    response.should be_redirect
  end

  it 'document attachment should be accessible only to the requested for user' do
    template = create_document_template(Workspace.primary_workspace, { 'restricted' => true })
    create_requested_document(template.id, User.current.id, @doc_ticket_note.id)
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    att = Account.current.attachments.build(content: file,
                            description: Faker::Lorem.characters(number: 10) ,
                            account_id: @doc_ticket_note.account_id ,
                            attachable_type: Helpdesk::Note,
                            attachable_id: @doc_ticket_note.id)
    att.save
    has_access = att.accessible_in_portal?
    expect(has_access).to be_truthy
  end

  it 'document attachment should not be accessible to other users' do
    template = create_document_template(Workspace.primary_workspace, { 'restricted' => true })
    create_requested_document(template.id, User.current.id + 1, @doc_ticket_note.id, nil, { 'restricted' => true })
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    att = Account.current.attachments.build(content: file,
                            description: Faker::Lorem.characters(number: 10) ,
                            account_id: @doc_ticket_note.account_id ,
                            attachable_type: Helpdesk::Note,
                            attachable_id: @doc_ticket_note.id)
    att.save
    has_access = att.accessible_in_portal?
    expect(has_access).to be_falsey
  end

  it 'attachment other than document should be accessible' do
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    att = Account.current.attachments.build(content: file,
                            description: Faker::Lorem.characters(number: 10) ,
                            account_id: @ticket_note.account_id ,
                            attachable_type: Helpdesk::Note,
                            attachable_id: @ticket_note.id)
    att.save
    has_access = att.accessible_in_portal?
    expect(has_access).to be_truthy
  end

  it "should fail ticket_permission access" do
    allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
    role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[edit_note])
    agent = add_test_agent(@account, { role: role.id })
    log_in(agent)
    allow_any_instance_of(Helpdesk::AttachmentsController).to receive(:current_user).and_return(agent)
    @ticket_note = create_note({source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'], ticket_id: @test_ticket.id, body: Faker::Lorem.paragraph, user_id: agent.id })
    file = fixture_file_upload('tables.docx', 'text/plain', :binary)
    @ticket_note.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @ticket_note.account_id)
    @ticket_note.save_note
    get :show, params: { id: @ticket_note.attachments.first.id }
    response.should be_redirect
    expect(response).to redirect_to '/support/login'
  ensure
    @ticket_note&.destroy
    role&.destroy
    agent&.destroy
  end

  it "should allow ticket_permission access" do
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    @test_ticket = create_ticket({ status: 2, requester_id: current_user.id, attachments: { resource: file, description: Faker::Lorem.characters(number: 10) } })
    get :show, params: { id: @test_ticket.attachments.first.id }
    response.should be_redirect
    response.body.should =~ /X-Amz-Signature/
  end

  it "should show an attachment in xml format" do
    get :show, params: { :id => @test_ticket.attachments.first.id }, :format => :xml
    response.body.should =~ /X-Amz-Signature/
    response.body.should =~ /attachment.txt/
  end

  it "should show an attachment in nmobile format" do
    get :show, params: { :id => @test_ticket.attachments.first.id }, :format => :nmobile
    response.body.should =~ /X-Amz-Signature/
    response.body.should =~ /attachment.txt/
  end

  it "should show note's attachment" do
    get :show, params: { :id => @ticket_note.attachments.first.id }
    response.should be_redirect
    response.body.should =~ /attachment.txt/
  end

  context 'requested item attachment cases' do
    before_all do
      @test_sr = create_service_request
      catalog_requested_item = @test_sr.requested_catalog_items.first
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      catalog_requested_item.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @test_sr.account_id)
      catalog_requested_item.save
      @attachment_id = catalog_requested_item.default_attachments.first.id
    end

    it "should show requested item's attachment" do
      get :show, params: { id: @attachment_id }
      response.should be_redirect
      response.body.should =~ /attachment.txt/
    end

    it "should delete requested item's attachment" do
      delete :destroy, params: { id: @attachment_id }
      response.status.should be_eql(302)
    end
  end

  it "should show note's attachment in all format" do
    get :show, params: { :id => @ticket_note.attachments.first.id }, :format =>:all
    response.should be_redirect
    response.body.should =~ /attachment.txt/
  end

  it "should show a config item's attachment" do
    config_item = create_config_item
    attachment = config_item.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                        description: Faker::Lorem.characters(number: 10),
                                        account_id: @account.id)
    attachment.save
    get :show, params: { :id => attachment.id }
    response.should be_redirect
    response.body.should =~ /X-Amz-Signature/
    response.body.should =~ /attachment.txt/
  end

  it "should delete a config item's attachment" do
    config_item = create_config_item
    attachment = config_item.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                               description: Faker::Lorem.characters(number: 10),
                                               account_id: @account.id)
    attachment.save
    delete :destroy, params: { id:  attachment.id }
    expect(config_item.reload.attachments.blank?).to be_truthy
  end

  it 'should not delete the config item attachment of another group which the user does not have access to' do
    new_group1 = create_group(@account, { name: 'Test Contract Group 1' })
    new_group2 = create_group(@account, { name: 'Test Contract Group 2' })
    config_item = create_config_item({ group_id: new_group2.id })
    attachment = config_item.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                               description: Faker::Lorem.characters(number: 10),
                                               account_id: @account.id)
    attachment.save
    agent = add_agent(@account, {group_id: new_group1.id, user_roles_attributes: ([{ role_id: create_role(privilege_list: ([:manage_contracts])).id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }])})
    log_in(agent)
    delete :destroy, params: { id:  attachment.id }
    flash[:notice].should be_eql(I18n.t('flash.general.access_denied'))
  end

  it 'should not delete the config item attachment of another workspace which the user does not have access to' do
    new_workspace = create_workspace(name: 'IT Equivalent', template_type: :it)
    config_item = create_config_item({ workspace_id: new_workspace.display_id})
    attachment = config_item.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                               description: Faker::Lorem.characters(number: 10),
                                               account_id: @account.id)
    attachment.save
    delete :destroy, params: { id:  attachment.id }
    flash[:notice].should be_eql(I18n.t('flash.general.access_denied'))
    new_workspace.destroy
  end

  it "should show a config contract's attachment" do
    current_time = Time.zone.now
    config_contract = create_contract(:current_data_attributes => { :start_date => current_time, :end_date => current_time+1.year} )
    attachment = config_contract.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                        description: Faker::Lorem.characters(number: 10),
                                        account_id: @account.id)
    attachment.save
    allow(controller).to receive(:scoper).and_return(@account.itil_attachments)
    get :show, params: { :id => attachment.id }
    response.should be_redirect
    response.body.should =~ /X-Amz-Signature/
    response.body.should =~ /attachment.txt/
  end

  it "delete config contracts attachment" do
    current_time = Time.zone.now
    config_contract = create_contract(current_data_attributes: { start_date: current_time, end_date: current_time + 1.year} )
    attachment = config_contract.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10), account_id: @account.id)
    attachment.save
    allow(controller).to receive(:scoper).and_return(@account.itil_attachments)
    delete :destroy, params: { id: config_contract.attachments.first.id }
    expect(config_contract.reload.attachments.blank?).to be_truthy
  end

  it 'should not delete the contract attachment of another group which the user does not have access to' do
    new_group1 = create_group(@account, { name: 'Test Contract Group 1' })
    new_group2 = create_group(@account, { name: 'Test Contract Group 2' })
    current_time = Time.zone.now
    config_contract = create_contract(group_id: new_group2.id, current_data_attributes: { start_date: current_time, end_date: current_time + 1.year} )
    attachment = config_contract.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10), account_id: @account.id)
    attachment.save
    agent = add_agent(@account, {group_id: new_group1.id, user_roles_attributes: ([{ role_id: create_role(privilege_list: ([:manage_contracts])).id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }])})
    log_in(agent)
    allow(controller).to receive(:scoper).and_return(@account.itil_attachments)
    delete :destroy, params: { id: config_contract.attachments.first.id }
    response.should be_redirect
    response.status.should be_eql(302)
  end

  it 'should not delete the contract attachment of another workspace which the user does not have access to' do
    current_time = Time.zone.now
    new_workspace = create_workspace(name: 'IT Equivalent', template_type: :it)
    config_contract = create_contract(current_data_attributes: { start_date: current_time, end_date: current_time + 1.year}, workspace_id: new_workspace.display_id )
    attachment = config_contract.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10), account_id: @account.id)
    attachment.save
    allow(controller).to receive(:scoper).and_return(@account.itil_attachments)
    delete :destroy, params: { id: config_contract.attachments.first.id }
    response.should be_redirect
    response.status.should be_eql(302)
  end

  it "should show an attachment to a customer" do
    user = add_new_user(@account)
    ticket = create_ticket({  status: 2,
                              requester_id: user.id,
                              attachments: {  resource: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                              description: Faker::Lorem.characters(number: 10)
                                              } })
    log_in(user)
    get :show, params: { :id => ticket.attachments.first.id }
    response.should be_redirect
    response.body.should =~ /X-Amz-Signature/
    response.body.should =~ /attachment.txt/
  end

  it "should show a solution article's attachment" do
    category = create_category
    folder = create_folder(:category_id => category.id)
    article = create_article(:folder_id => folder.id)
    attachment = article.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                            description: Faker::Name.first_name,
                                            account_id: article.account_id)
    attachment.save
    get :show, params: { :id => attachment.id }
    response.should be_redirect
    response.body.should =~ /X-Amz-Signature/
    response.body.should =~ /attachment.txt/
  end

  it "should not show a solution article's attachment when the user does not access view solution article privilege" do
    role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[edit_note])
    agent = add_test_agent(@account, { role: role.id })
    log_in(agent)
    category = create_category
    folder = create_folder(category_id: category.id, visibility:  Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups])
    article = create_article(folder_id: folder.id)
    attachment = article.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                           description: Faker::Name.first_name,
                                           account_id: article.account_id)
    attachment.save
    get :show, params: { id: attachment.id }
    response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
  end

  it "should show a solution article's attachment when the account is in esm and articles are created in default category" do
    attachment = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    allow_any_instance_of(Helpdesk::AttachmentDownload::Helper).to receive(:can_download_solution_article?).and_return(true)
    role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_solutions, :manage_solutions])
    role.instance_variable_set(:@central_changes, nil)
    RoleUpdateService.new({role_obj: role}).call
    agent = add_test_agent(@account, { role: role.id })
    log_in(agent)
    workspace = create_workspaces({state: Workspace::WORKSPACE_STATE[:active]})
    category = create_category(workspace_id: workspace.display_id)
    folder = create_folder(category_id: category.id, is_default: true, workspace_id: workspace.display_id)
    article = create_article(folder_id: folder.id, workspace_id: workspace.display_id)
    attachment = article.attachments.build(content: attachment,
                                           description: Faker::Name.first_name,
                                           account_id: article.account_id)
    attachment.save
    get :show, params: { id: attachment.id }
    response.body.should =~ /attachment.txt/
  end

  it "should show an account's logo" do
    logo = @account.build_logo(content: fixture_file_upload('image.gif', 'image/gif', :binary),
                                description: 'logo',
                                account_id: @account.id)
    logo.save
    get :show, params: { :id => logo.id }
    response.should be_redirect
    response.body.should =~ /X-Amz-Signature/
    response.body.should =~ /image.gif/
  end

  it "should show a forum post's attachment" do
    post = quick_create_post
    attachment = post.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                        description: Faker::Lorem.characters(number: 10),
                                        account_id: @account.id)
    attachment.save
    get :show, params: { :id => attachment.id }
    response.should be_redirect
    response.body.should =~ /X-Amz-Signature/
    response.body.should =~ /attachment.txt/
  end

   it "should show a form template's attachment" do
    tkt_template = create_tkt_template({:name => Faker::Name.name,:account_id => @account.id,
                    :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
    attachment = tkt_template.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                        description: Faker::Lorem.characters(number: 10),
                                        account_id: @account.id)
    attachment.save
    get :show, params: { :id => attachment.id }
    response.should be_redirect
    response.body.should =~ /X-Amz-Signature/
    response.body.should =~ /attachment.txt/
  end

  it "should show a data export's attachment" do
    data_export = FactoryBot.build(:data_export, :account_id => @account.id, :user_id => @agent.id)
    data_export.save!  # Save parent first
    data_export.create_attachment(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                  description: Faker::Lorem.characters(number: 10),
                                  account_id: @account.id)
    get :show, params: { :id => data_export.attachment.id }
    response.should be_redirect
    response.body.should =~ /X-Amz-Signature/
    response.body.should =~ /attachment.txt/
  end
  it "should show a itil note's attachment" do
    problem = create_problem
    itil_note = FactoryBot.build(:itil_note, account_id: @account.id, user_id: @agent.id,notable_type: "Itil::Problem", notable_id: problem.id)
    itil_note.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                  description: Faker::Lorem.characters(number: 10),
                                  account_id: @account.id)
    itil_note.save
    get :show, params: { :id => itil_note.attachments.first.id }
    response.should be_redirect
    response.body.should =~ /X-Amz-Signature/
    response.body.should =~ /attachment.txt/
  end

  %W(change problem release).each do |module_type|
    context "#{module_type} attachments cases" do
      before(:each) do
        primary_ws = Workspace.primary_workspace
        role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_changes, :view_problems, :view_releases, :edit_problems, :edit_changes, :edit_releases])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_ws.display_id, observer_of: [], roles: [{ role_id: role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        @module_obj = safe_send("create_#{module_type}", { owner_id: agent.id })
        @module_obj.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                      description: Faker::Lorem.characters(number: 10),
                                      account_id: @account.id)
        @module_obj.save
      end

      it "should show a #{module_type}'s attachment" do
        get :show, params: { id: @module_obj.attachments.first.id }
        response.should be_redirect
        response.body.should =~ /X-Amz-Signature/
        response.body.should =~ /attachment.txt/
      end

      it "agent having permission to a particular #{module_type}'s attachment should be able to destroy" do
        delete :destroy, params: { id: @module_obj.attachments.first.id }
        expect(@module_obj.reload.attachments.blank?).to be_truthy
      end

      it "agent not having permission to a particular #{module_type}'s attachment should not be able to destroy" do
        primary_ws = Workspace.primary_workspace
        role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_changes, :view_problems, :view_releases, :delete_problems, :delete_changes, :delete_releases])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_ws.display_id, observer_of: [], roles: [{ role_id: role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        allow(Current).to receive(:private_api?).and_return(false)
        delete :destroy, params: { id: @module_obj.attachments.first.id }
        expect(@module_obj.reload.attachments.blank?).to be_falsey
      end

      it "owners not having edit permission to a particular #{module_type}'s attachment should not be able to destroy" do
        primary_ws = Workspace.primary_workspace
        role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_changes, :view_problems, :view_releases])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_ws.display_id, observer_of: [], roles: [{ role_id: role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        @module_obj = safe_send("create_#{module_type}", { owner_id: agent.id })
        @module_obj.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                      description: Faker::Lorem.characters(number: 10),
                                      account_id: @account.id)
        @module_obj.save
        delete :destroy, params: { id: @module_obj.attachments.first.id }
        expect(@module_obj.reload.attachments.blank?).to be_falsey
        response.status.should be_eql(302)
      end

      it "current user blank case in #{module_type}'s attachment should not be able to destroy" do
        allow(Current).to receive(:private_api?).and_return(false)
        allow_any_instance_of(Helpdesk::AttachmentsController).to receive(:current_user).and_return(@agent)
        allow_any_instance_of(Helpdesk::AttachmentsController).to receive_message_chain(:current_user, :blank?).and_return(true)
        delete :destroy, params: { id: @module_obj.attachments.first.id }
        expect(@module_obj.reload.attachments.blank?).to be_falsey
      end
    end
  end

  describe 'problem fields attachment cases' do
    before(:each) do
      primary_ws = Workspace.primary_workspace
      role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_problems, :edit_problems])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], roles: [{ role_id: role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      @problem_obj = safe_send('create_problem', { owner_id: agent.id })
    end

    %w(problem_cause problem_impact problem_symptom).each do |problem_field|
      it "test #{problem_field} attachment should be able to deletable" do
        build_planning_field(@problem_obj, problem_field)
        obj = @problem_obj.send(problem_field)
        obj.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10), account_id: @account.id)
        obj.save
        delete :destroy, params: { id: obj.attachments.first.id }
        expect(obj.reload.attachments.blank?).to be_truthy
      end
    end
  end

  describe 'change fields attachment cases' do
    before(:each) do
      primary_ws = Workspace.primary_workspace
      role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_changes, :edit_changes])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], roles: [{ role_id: role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      @change_obj = safe_send('create_change', { owner_id: agent.id })
    end

    %w[change_reason change_impact change_plan backout_plan change_review].each do |change_field|
      it "test #{change_field} attachment should be able to deletable" do
        build_planning_field(@change_obj, change_field)
        obj = @change_obj.send(change_field)
        obj.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10), account_id: @account.id)
        obj.save
        delete :destroy, params: { id: obj.attachments.first.id }
        expect(obj.reload.attachments.blank?).to be_truthy
      end

      it "test #{change_field} attachment as user does not have privilege" do
        build_planning_field(@change_obj, change_field)
        obj = @change_obj.send(change_field)
        obj.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10), account_id: @account.id)
        obj.save
        allow_any_instance_of(Helpdesk::AttachmentsController).to receive(:privilege?).with(:edit_changes, options: {workspace_id: @change_obj.workspace_id }).and_return(false)
        delete :destroy, params: { id: obj.attachments.first.id }
        expect(obj.reload.attachments.blank?).to be_falsey
      end
    end

    it 'fail to delete a change_impact field as current user does not have privilege' do
      change_field = 'change_impact'
      build_planning_field(@change_obj, change_field)
      obj = @change_obj.send(change_field)
      obj.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10), account_id: @account.id)
      obj.save
      allow_any_instance_of(Helpdesk::AttachmentsController).to receive(:privilege?).with(:edit_changes, options: {workspace_id: @change_obj.workspace_id }).and_return(false)
      allow(Current).to receive(:private_api?).and_return(false)
      delete :destroy, params: { id: obj.attachments.first.id }
      expect(obj.reload.attachments.blank?).to be_falsey
    end
  end

  describe 'non login attachment accessible test cases' do
    it "should not show private note's attachment for non login page when tried with ticket access token" do
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket_note = create_ticket_note(@test_ticket, file, true)
      user = add_new_user(@account)
      log_in(user)
      user.destroy
      get :show, params: {id: ticket_note.attachments.first.id, access_token: @test_ticket.access_token}
      response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
    end

    it "should show public note's attachment for non login page when tried with ticket access token" do
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket_note = create_ticket_note(@test_ticket, file)
      user = add_new_user(@account)
      log_in(user)
      user.destroy
      get :show, params: {id: ticket_note.attachments.first.id, access_token: @test_ticket.access_token}
      response.should be_redirect
      response.body.should =~ /X-Amz-Signature/
      response.body.should =~ /attachment.txt/
    end

    it "should show ticket attachment for non login page when tried with ticket access token" do
       ticket = create_ticket({ status: 2,
                attachments: {  resource: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                    description: Faker::Lorem.characters(number: 10)
                } })
      user = add_new_user(@account)
      log_in(user)
      user.destroy
      get :show, params: {id: ticket.attachments.first.id, access_token: ticket.access_token}
      response.should be_redirect
      response.body.should =~ /X-Amz-Signature/
      response.body.should =~ /attachment.txt/
    end

    it "should show deleted ticket attachment for non login page when tried with ticket access token" do
      ticket = create_ticket({ status: 2,
                attachments: {  resource: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                    description: Faker::Lorem.characters(number: 10)
                } })
      ticket.deleted = true
      ticket.save
      user = add_new_user(@account)
      log_in(user)
      user.destroy
      get :show, params: {id: ticket.attachments.first.id, access_token: ticket.access_token}
      response.should be_redirect
      response.body.should =~ /X-Amz-Signature/
      response.body.should =~ /attachment.txt/
    end
  end

  describe 'deleted note attachment accessible cases' do
    it "soft deleted public note attachment should not be accessible" do
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket_note = create_ticket_note(@test_ticket, file)
      ticket_note.deleted = true
      ticket_note.save
      get :show, params: {id: ticket_note.attachments.first.id}
      response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
    end

    it "soft deleted private note attachment should not be accessible" do
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket_note = create_ticket_note(@test_ticket, file, true)
      ticket_note.deleted = true
      ticket_note.save
      get :show, params: {id: ticket_note.attachments.first.id}
      response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
    end

    it "soft deleted public note attachment should not be accessible with access token" do
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket_note = create_ticket_note(@test_ticket, file)
      ticket_note.deleted = true
      ticket_note.save
      get :show, params: {id: ticket_note.attachments.first.id, access_token: @test_ticket.access_token}
      response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
    end

    it "soft deleted private note attachment should not be accessible with access token" do
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket_note = create_ticket_note(@test_ticket, file, true)
      ticket_note.deleted = true
      ticket_note.save
      get :show, params: {id: ticket_note.attachments.first.id, access_token: @test_ticket.access_token}
      response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
    end
  end

  describe 'release fields attachment cases' do
    before(:each) do
      primary_ws = Workspace.primary_workspace
      role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_releases, :edit_releases])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], roles: [{ role_id: role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      @release_obj = safe_send('create_release', { owner_id: @module_agent.id })
    end

    %w[build_plan test_plan].each do |release_field|
      it "test #{release_field} attachment should be able to deletable" do
        build_planning_field(@release_obj, release_field)
        obj = @release_obj.send(release_field)
        obj.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10), account_id: @account.id)
        obj.save
        delete :destroy, params: { id: obj.attachments.first.id }
        expect(obj.reload.attachments.blank?).to be_truthy
      end

       it "test #{release_field} attachment should not be able to deletable" do
        build_planning_field(@release_obj, release_field)
        obj = @release_obj.send(release_field)
        obj.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary), description: Faker::Lorem.characters(number: 10), account_id: @account.id)
        obj.save
        allow_any_instance_of(Helpdesk::AttachmentsController).to receive(:privilege?).with(:edit_releases, options: {workspace_id: @release_obj.workspace_id }).and_return(false)
        delete :destroy, params: { id: obj.attachments.first.id }
        expect(obj.reload.attachments.blank?).to be_falsey
      end
    end
  end

  it 'should render the content of an attached file' do
    ticket = create_ticket({ status: 2,
                              attachments: {  resource: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                              description: Faker::Lorem.characters(number: 10)
                                              } })
    get :text_content, params: { :id => ticket.attachments.first.id }
    response.body.force_encoding("UTF-8").should be_eql(File.read("#{Rails.root}/spec/fixtures/files/attachment.txt"))
  end

  # Delete actions
  it "should delete a shared attachment" do
    now = (Time.now.to_f*1000).to_i
    canned_response = create_response( {title: "Recent Canned_Responses Hepler #{now}", content_html: Faker::Lorem.paragraph,
      visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents],
      attachments: { resource: fixture_file_upload('attachment.txt', 'text/plain', :binary),
        description: Faker::Lorem.characters(number: 10)
      }
    })
    shared_attachment = canned_response.shared_attachments.first
    note = @test_ticket.notes.build(note_body_attributes: {body: Faker::Lorem.characters(number: 10)},
                              private: false,
                              account_id: @test_ticket.account_id,
                              user_id: @agent.id)
    note.shared_attachments.build(account_id: canned_response.account_id,
                                  attachment: shared_attachment.attachment)
    note.save
    delete :unlink_shared, params: { :note_id => note.id, :id => note.shared_attachments.first.attachment.id }
    note.reload
    note.shared_attachments.first.should be_nil
  end

  it "should fail to delete a shared attachment because of no privilege" do
    now = (Time.now.to_f*1000).to_i
    canned_response = create_response( {title: "Recent Canned_Responses Hepler #{now}", content_html: Faker::Lorem.paragraph,
      visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents],
      attachments: { resource: fixture_file_upload('attachment.txt', 'text/plain', :binary),
        description: Faker::Lorem.characters(number: 10)
      }
    })
    shared_attachment = canned_response.shared_attachments.first
    note = @test_ticket.notes.build(note_body_attributes: {body: Faker::Lorem.characters(number: 10)},
                              private: false,
                              account_id: @test_ticket.account_id,
                              user_id: @agent.id)
    note.shared_attachments.build(account_id: canned_response.account_id,
                                  attachment: shared_attachment.attachment)
    note.save
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets, nil, {options: {}}).and_return(false)
    delete :unlink_shared, params: { :note_id => note.id, :id => note.shared_attachments.first.attachment.id }
    flash[:notice].should be_eql(I18n.t('flash.general.access_denied'))
    response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
  end

  it "should fail to delete note's attachment if custom_agent has no edit_note privilege and edit_note_own privilege" do
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(User).to receive(:privilege?).with(:edit_note).and_return(false)
    allow_any_instance_of(User).to receive(:privilege?).with(:edit_note_own).and_return(false)
    delete :destroy, params: { id: @ticket_note.attachments.first.id }
    @test_ticket.reload
    @test_ticket.attachments.first.should_not be_nil
  end

  it "should delete a ticket's attachment" do
    delete :destroy, params: { :id => @test_ticket.attachments.first.id }
    @test_ticket.reload
    @test_ticket.attachments.first.should be_nil
  end

  it "should delete a solution article's attachment" do
    category   = create_category
    folder     = create_folder(category_id: category.id)
    article    = create_article(folder_id: folder.id)
    attachment = article.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                            description: Faker::Name.first_name,
                                            account_id: article.account_id)
    attachment.save

    delete :destroy, params: { id: article.attachments.first.id }
    article.reload
    article.attachments.first.should be_nil
  end

  it "should delete an account's logo" do
    logo = @account.build_logo(content: fixture_file_upload('image.gif', 'image/gif', :binary),
                                description: 'logo',
                                account_id: @account.id)
    logo.save
    delete :destroy, params: { id: logo.id }
    @account.reload
    @account.logo.should be_nil
  end

  it "should delete a forum post's attachment" do
    post = quick_create_post
    attachment = post.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                        description: Faker::Lorem.characters(number: 10),
                                        account_id: @account.id)
    attachment.save
    delete :destroy, params: { id: attachment.id }
    post.reload
    post.attachments.first.should be_nil
  end

  it "should delete a customer's avatar" do
    user = add_new_user(@account)
    attachment = user.build_avatar(content: fixture_file_upload('image.gif', 'image/gif'),
                                    description: Faker::Lorem.characters(number: 10),
                                    account_id: @account.id)
    attachment.save
    delete :destroy, params: { id: attachment.id }
    user.reload
    user.avatar.should be_nil
  end

  it "should not show private note's attachment for requester if NOTE is not forwarded" do
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    ticket_note = create_ticket_note(@test_ticket, file, true)
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    allow_any_instance_of(Helpdesk::Note).to receive(:requester_can_download_private_note).and_return(false)
    get :show, params: {id: ticket_note.attachments.first.id}
    response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
  ensure
    ticket_note&.destroy
  end

  it "should show private note's attachment for requester if note is forwarded" do
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    ticket_note = create_ticket_note(@test_ticket, file, true)
    ticket_note.update!(meta_info: { "to_cc_bcc_ids" => [current_user.id] })
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    allow_any_instance_of(Helpdesk::Note).to receive(:requester_can_download_private_note).and_return(true)
    get :show, params: {id: ticket_note.attachments.first.id}
    response.should be_redirect
  ensure
    ticket_note&.destroy
  end

  it "should show ticket note's attachment for requester of the ticket" do
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    get :show, params: {id: @ticket_note.attachments.first.id}
    response.should be_redirect
  end

  it "should show note's attachment to department head" do
    test_department = create_department
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    ticket_note = create_test_ticket_and_note(test_department, file)
    assign_department_to_agent(test_department)
    get :show, params: {id: ticket_note.attachments.first.id}
    response.should be_redirect
  ensure
    ticket_note&.destroy
    test_department&.destroy
  end

  it 'should show attachment in public ticket page' do
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    ticket_note = create_ticket_note(@test_ticket, file)
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    get :show, params: {id: @ticket_note.attachments.first.id, access_token: @test_ticket.access_token}
    response.should be_redirect
  ensure
    ticket_note&.destroy
  end

  it 'should show attachment in public approvals page' do
    user = add_new_user(@account)
    approval = create_approval({ approvable_id:@test_ticket.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]})
    token = JWT.encode([approval.id], Helpdesk::SECRET_2)
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    get :show, params: {id:@test_ticket.attachments.first.id, approval_token: token}
    response.should be_redirect
  ensure
    approval&.destroy
  end

  it 'should not show ticket attachment in public approvals page for invalid access token' do
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    token = JWT.encode(nil, Helpdesk::SECRET_2)
    get :show, params: {id:@test_ticket.attachments.first.id, approval_token: token}
    response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
  end

  it 'should not show change attachment in public approvals page for invalid access token' do
    change = create_change({requester_id: @agent.id})
    change.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
    change.save
    allow_any_instance_of(Helpdesk::AttachmentsController).to receive(:current_user).and_return(nil)
    allow_any_instance_of(User).to receive(:privilege?).and_return(false)
    token = JWT.encode(nil, Helpdesk::SECRET_2)
    get :show, params: {id: change.attachments.first.id, approval_token: token}
    response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
  end

  it "should show change's attachment for requester" do
    change = create_change({requester_id: @agent.id})
    change.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
    change.save
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    get :show, params: {id: change.attachments.first.id}
    response.should be_redirect
  ensure
    change&.destroy
  end

  it "should show attachment in change public approvals page" do
    change = create_change
    change_review = create_change_review(change)
    user = add_new_user(@account)
    approval = create_approval({approvable_id: change.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Itil::Change'})
    allow_any_instance_of(User).to receive(:privilege?).and_return(false)
    token = JWT.encode([approval.id], Helpdesk::SECRET_2)
    get :show, params: {id: change_review.attachments.first.id, approval_token: token}
    response.should be_redirect
  ensure
    change&.destroy
    change_review&.destroy
  end

  it "should show change's attachment in public approvals page" do
    user = add_new_user(@account)
    change = create_change({requester_id: @agent.id})
    change.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                             description: Faker::Lorem.characters(number: 10),
                             account_id: @account.id)
    change.save
    approval = create_approval({approvable_id: change.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Itil::Change'})
    allow_any_instance_of(User).to receive(:view_changes).and_return(false)
    allow_any_instance_of(Helpdesk::AttachmentsController).to receive(:current_user).and_return(nil)
    token = JWT.encode([approval.id], Helpdesk::SECRET_2)
    get :show, params: {id: change.attachments.first.id, approval_token: token}
    response.should be_redirect
  ensure
    change&.destroy
  end

  it "should not show change review's attachment in public approvals page for invalid token" do
    change = create_change
    user = add_new_user(@account)
    change_review = create_change_review(change)
    approval = create_approval({approvable_id: change.id, member_id: user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approvable_type: 'Itil::Change'})
    allow_any_instance_of(User).to receive(:privilege?).and_return(false)
    token = JWT.encode([approval.id + 1000 ], Helpdesk::SECRET_2)
    get :show, params: {id: change_review.attachments.first.id, approval_token: token}
    response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
  ensure
    change&.destroy
    change_review&.destroy
  end

  it 'should show attachment in archived ticket' do
    test_tkt = create_ticket({ status: 5, attachments: {resource: fixture_file_upload('/attachment.txt', 'text/plain') , description: Faker::Lorem.characters(number: 10)}, requester_id: @agent.id })
    tkt_id = test_tkt.id
    stub_archived_lego_record(tkt_id)
    arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
    expect(arch_ticket).should_not be_nil
    allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
    get :show, params: { id: test_tkt.attachments.first.id }
    response.should be_redirect
  end

  it "should download a change's attachment by the requester" do
    change = create_change({ requester_id: @agent.id })
    change.attachments.build(content: fixture_file_upload('image33kb.jpg', 'image/jpg'),
                           description: Faker::Lorem.characters(number: 10),
                           account_id: @account.id)
    change.save
    allow_any_instance_of(User).to receive(:privilege?).and_return(false)
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    get :show, params: {id: change.attachments.first.id }
    response.should be_redirect
  ensure
    change&.destroy
  end

  it "should show a change review attachment by the requester of the change" do
    change = create_change({ requester_id: @agent.id })
    change_review = create_change_review(change)
    allow_any_instance_of(User).to receive(:privilege?).and_return(false)
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    get :show, params: {id: change_review.attachments.first.id}
    response.should be_redirect
  ensure
    change&.destroy
    change_review&.destroy
  end

  it "should show portal's attachment" do
    attachment = @account.attachments.build({ content: fixture_file_upload('image33kb.jpg', 'image/jpg'), attachable_type: 'Portal', attachable_id: @test_ticket.id})
    attachment.save!
    get :show, params: {id: attachment.id}
    response.should be_redirect
  ensure
    attachment&.destroy
  end

  it "should show portal attachment with json format" do
    attachment = @account.attachments.build({ content: fixture_file_upload('image33kb.jpg', 'image/jpg'), attachable_type: 'Portal', attachable_id: @test_ticket.id})
    attachment.save!
    get :show, params: {id: attachment.id, format: :json}
    expect(JSON.parse(response.body)).to eq({'access_denied' => true})
  ensure
    attachment&.destroy
  end

  it "should show a solution article's attachment based on visibility of folder" do
    category = create_category
    folder = create_folder(category_id: category.id)
    article = create_article(folder_id: folder.id)
    attachment = article.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                           description: Faker::Name.first_name,
                                           account_id: article.account_id)
    attachment.save
    allow_any_instance_of(User).to receive(:privilege?).and_return(false)
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    get :show, params: {id: attachment.id}
    response.should be_redirect
  ensure
    article&.destroy
    attachment&.destroy
  end

  it "should show a solution article's attachment based on visibility of folder" do
    category = create_category
    folder = create_folder(category_id: category.id)
    article = create_article(folder_id: folder.id)
    attachment = article.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                           description: Faker::Name.first_name,
                                           account_id: article.account_id)
    attachment.save
    allow_any_instance_of(User).to receive(:privilege?).and_return(false)
    get :show, params: {id: attachment.id}
    response.should be_redirect
  ensure
    article&.destroy
    attachment&.destroy
  end

  it "should not show a solution article for requester when folder visibility is agent groups" do
    category = create_category
    folder = create_folder(category_id: category.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups])
    article = create_article(folder_id: folder.id)
    attachment = article.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                           description: Faker::Name.first_name,
                                           account_id: article.account_id)
    attachment.save
    allow_any_instance_of(User).to receive(:privilege?).and_return(false)
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    get :show, params: {id: attachment.id}
    response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
  ensure
    article&.destroy
    attachment&.destroy
  end

  describe "Security issue with chrome PDF Viewer without CDN feature" do
     before_all do
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      @test_ticket = create_ticket({
        status: 2,
        attachments: {
          resource: file,
          description: Faker::Lorem.characters(number: 10)
        }
      })
    end

    it "should force download PDF attachment in chrome" do

      attachment = @test_ticket.attachments.first
      attachment.content_content_type = 'application/pdf'
      attachment.save!

      @request.env['HTTP_USER_AGENT'] = 'Chrome/91.0.4472.106'

      get :show, params: { id: attachment.id }
      response.should be_redirect
      response.body.should =~ /attachment.txt/
      response.body.should =~ /response-content-disposition=attachment/
    end

    it "should not force download PDF attachment in other browser" do
      attachment = @test_ticket.attachments.first
      attachment.content_content_type = 'application/pdf'
      attachment.save!

      # Setting firefox as user agent
      @request.env['HTTP_USER_AGENT'] = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10.14; rv:89.0) Gecko/20100101 Firefox/89.0"

      get :show, params: { id: attachment.id }
      response.should be_redirect
      response.body.should =~ /attachment.txt/
      response.body.should_not =~ /response-content-disposition=attachment/
    end
  end

  describe "enable CDN feature" do
    before_all do
      CloudAdapter::Cdn.enable!
      @account.add_feature(:attachments_from_cdn)
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      @test_ticket = create_ticket({
        status: 2,
        attachments: {
          resource: file,
          description: Faker::Lorem.characters(number: 10)
        }
      })
    end

    after { CloudAdapter::Cdn.enable_for_signups! }

    it "should show an attachment" do
      get :show, params: { :id => @test_ticket.attachments.first.id }
      response.should be_redirect
      response.body.should =~ /#{CLOUD_FRONT_CONFIG[:key_pair_id]}/
      response.body.should =~ /attachment.txt/
    end

    it "should force download PDF attachment in chrome" do

      attachment = @test_ticket.attachments.first
      attachment.content_content_type = 'application/pdf'
      attachment.save!

      @request.env['HTTP_USER_AGENT'] = 'Chrome/91.0.4472.106'

      get :show, params: { id: attachment.id }
      response.should be_redirect
      response.body.should =~ /attachment.txt/
      response.body.should =~ /response-content-disposition=attachment/
    end

    it "should not force download PDF attachment in in other browser" do
      attachment = @test_ticket.attachments.first
      attachment.content_content_type = 'application/pdf'
      attachment.save!

      # Setting firefox as user agent
      @request.env['HTTP_USER_AGENT'] = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10.14; rv:89.0) Gecko/20100101 Firefox/89.0"

      get :show, params: { id: attachment.id }
      response.should be_redirect
      response.body.should =~ /attachment.txt/
      response.body.should_not =~ /response-content-disposition=attachment/
    end
  end

  it "should set content type from whitelisted extensions" do
    allow_any_instance_of(Account).to receive(:utf8_encoding_for_text_files?).and_return(:true)
    attachment = create_sample_attachment
    attachment.reload.content_content_type.should be_eql(Helpdesk::Attachment::PLAIN_TEXT_WITH_UTF8_ENCODING)
  end

  it "should set binary content type for non whitelisted extensions" do
    file = fixture_file_upload('/custom_translation/translation.yml', 'text/yml', :binary)
    attachment = @account.attachments.build({
      content: file
    })
    attachment.description = "public"
    attachment.attachable_type = "Image Upload"
    attachment.save
    attachment.reload.content_content_type.should be_eql("application/octet-stream")
  end

  it "should destroy a attachment in change custom planning field" do
    begin
      field = @account.change_planning_fields.build({ label: Faker::Lorem.characters(number: 10), field_type: "planning_field",
                                                      field_options: { "meta": { visible_in_portal: true, editable_in_portal: true, required_in_portal: false } },
                                                      description: "", active: true, position: 22, choices: [] })
      field.name = Faker::Lorem.characters(number: 6)
      field.save
      change = create_change
      chn_analysis_plan = change.change_analysis_plans.new({ field_id: field.id, description_html: Faker::Lorem.characters(number: 10) })
      chn_analysis_plan.user_id = User.current.id
      chn_analysis_plan.save
      attachment = chn_analysis_plan.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                                       description: Faker::Lorem.characters(number: 10),
                                                       account_id: @account.id)
      attachment.save
      delete :destroy, params: { id: attachment.id }
      chn_analysis_plan.reload
      chn_analysis_plan.attachments.first.should be_nil
    ensure
      field.destroy
    end
  end

  it "should render freshdesk attachment" do
    attachment = create_sample_attachment
    attachment_json = Helpdesk::AttachmentBlueprint.render_as_json(attachment, view: :private_api)
    fd_attachment_list(attachment_json, Random.rand(999))
  end

  it "should destroy a attachment in survey thanks image" do
    file = fixture_file_upload('image.gif', 'image/gif', :binary)
    survey = @account.surveys.last
    attachment = @account.attachments.build({
      content: file
    })
    attachment.description = "public"
    attachment.attachable_type = "Survey"
    attachment.save
    survey.thanks_img = attachment
    delete :destroy, params: { id: attachment.id }
    Helpdesk::Attachment.find_by(id: attachment.id).should be_nil
  end

  it "should  destroy survey attachment with manage_customer_satisfaction_surveys permission" do
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, {options: {}}).and_return(false)
    allow_any_instance_of(User).to receive(:privilege?).with(:manage_customer_satisfaction_surveys, nil, {options: {}}).and_return(true)
    file = fixture_file_upload('image.gif', 'image/gif', :binary)
    survey = @account.surveys.last
    attachment = @account.attachments.build({
      content: file
    })
    attachment.description = "public"
    attachment.attachable_type = "Survey"
    attachment.save
    survey.thanks_img = attachment
    delete :destroy, params: { id: attachment.id }
    Helpdesk::Attachment.find_by(id: attachment.id).should be_nil
  end

   it "should not destroy survey attachment without needed permission" do
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, {options: {}}).and_return(false)
    allow_any_instance_of(User).to receive(:privilege?).with(:manage_customer_satisfaction_surveys, nil, {options: {}}).and_return(false)
    file = fixture_file_upload('image.gif', 'image/gif', :binary)
    survey = @account.surveys.last
    attachment = @account.attachments.build({
      content: file
    })
    attachment.description = "public"
    attachment.attachable_type = "Survey"
    attachment.save
    survey.thanks_img = attachment
    delete :destroy, params: { id: attachment.id }
    Helpdesk::Attachment.find_by(id: attachment.id).should_not be_nil
    expect(response).to redirect_to "/support/login"
  end

  it "should create attachment with skip file type validation" do
    Config.clear_cache_for(:whitelisted_attachment_extensions)
    Config.whitelisted_attachment_extensions = { whitelisted_attachment_extensions: ['.pdf'], allow_empty_extension: false}
    file = fixture_file_upload('image.gif', 'image/gif', :binary)
    attachment = @account.attachments.build({ content: file })
    attachment.skip_file_type_validation = true
    attachment.save
    expect(Helpdesk::Attachment.find_by(id: attachment.id)).not_to eq nil
  ensure
    Config.clear_cache_for(:whitelisted_attachment_extensions)
    Config.destroy_whitelisted_attachment_extensions!
  end

  context 'MultiLingual Attachments' do

    before_all do
      @workspace = Workspace.primary_workspace.make_current
    end

    def create_translation_attachment
      file = fixture_file_upload('/multi_lingual/translation.yml', 'text/yml', :binary)
      attachment = @account.attachments.build({
        content: file
      })
      attachment.attachable_type = 'MultiLingual::MasterDownload'
      attachment.attachable_id = @workspace.id
      attachment.save
      attachment
    end

    it 'should force download translation attachments' do
      attachment = create_translation_attachment
      get :show, params: { id: attachment.id }
      response.should be_redirect
      response.body.should =~ /translation.yml/
    end
  end

  context 'ESM Enabled Case - Document Template' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @primary_ws.make_current
    end

    before(:each) do
      tmpdir = Dir.mktmpdir
      File.open(File.join(tmpdir, 'tst.docx'), "w+") { |f| f.write 'testing' }
      file = fixture_file_upload(File.join(tmpdir, 'tst.docx'), 'text/plain', :binary)
      @attachment = @account.itil_attachments.build({content: file})
      @attachment.content_file_size = Faker::Number.number(digits: 3)
      @attachment.save
      @doc = @primary_ws.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
      @doc.attachment = @attachment
      @doc.save
    end

    it 'should destroy document template attachment' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:edit_service_catalog, nil, {options: {}}).and_return(true)
      delete :destroy, params: { id: @attachment.id }
      Helpdesk::Attachment.find_by(id: @attachment.id).should be_nil
    end

    it 'should not destroy attachment without needed permission' do
      allow_any_instance_of(User).to receive(:privilege?).with(:edit_service_catalog, nil, {options: {}}).and_return(false)
      delete :destroy, params: { id: @attachment.id }
      response.should be_redirect
    end
  end

    it 'should download requested document attachment with hr_data_management enabled when requested_document is raised by current user' do
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket = create_ticket({
          status: 2,
          attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
          }
        })
      ticket_note = create_note({source: 7,
                                ticket_id: ticket.id,
                                body: Faker::Lorem.paragraph,
                                user_id: @agent.id,
                                })
      ticket_note.save_note
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Helpdesk::Note,
        attachable_id: ticket_note.id)
      att.save
      template = create_document_template(Workspace.primary_workspace)
      create_requested_document(template.id, User.current.id, ticket_note.id, rand(1..10))
      get :show, params: { id: att.id }
      assert_response(302)
    end

    it 'should download requested document attachment with hr_data_management enabled when requested for other users' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[generate_view_docs generate_view_restricted_docs manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      agent.make_current
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket = create_ticket({
          status: 2,
          attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
          }
        })
      ticket_note = create_note({source: 7,
                                ticket_id: ticket.id,
                                body: Faker::Lorem.paragraph,
                                user_id: @agent.id,
                                })
      ticket_note.save_note
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Helpdesk::Note,
        attachable_id: ticket_note.id)
      att.save
      template = create_document_template(Workspace.primary_workspace)
      create_requested_document(template.id, rand(1..10), ticket_note.id, rand(1..10))
      get :show, params: { id: att.id }
      assert_response(302)
    end

    it 'should download requested document attachment with hr_data_management enabled when logged in as customer' do
      user = create_dummy_customer
      log_in(user)
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket = create_ticket({
          status: 2,
          attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
          }
        })
      ticket_note = create_note({source: 7,
                                ticket_id: ticket.id,
                                body: Faker::Lorem.paragraph,
                                user_id: user.id,
                                })
      ticket_note.save_note
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Helpdesk::Note,
        attachable_id: ticket_note.id)
      att.save
      template = create_document_template(Workspace.primary_workspace, { 'restricted' => false })
      create_requested_document(template.id, rand(1..10), ticket_note.id, rand(1..10))
      get :show, params: { id: att.id }
      assert_response(302)
    end

    it 'should not download requested document attachment with hr_data_management enabled when agent does not have ticket permission' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[generate_view_docs generate_view_restricted_docs])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      agent.make_current
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket = create_ticket({
          status: 2,
          attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
          }
        })
      ticket_note = create_note({source: 7,
                                ticket_id: ticket.id,
                                body: Faker::Lorem.paragraph,
                                user_id: @agent.id,
                                })
      ticket_note.save_note
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Helpdesk::Note,
        attachable_id: ticket_note.id)
      att.save
      template = create_document_template(Workspace.primary_workspace)
      create_requested_document(template.id, rand(1..10), ticket_note.id, Catalog::RequestedItem.first&.id)
      get :show, params: { id: att.id }
      assert_response(302)
    end

    it 'should download requested document attachment with hr_data_management enabled when document template is restricted' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[generate_view_docs generate_view_restricted_docs manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      agent.make_current
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket = create_ticket({
          status: 2,
          attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
          }
        })
      ticket_note = create_note({source: 7,
                                ticket_id: ticket.id,
                                body: Faker::Lorem.paragraph,
                                user_id: @agent.id,
                                })
      ticket_note.save_note
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Helpdesk::Note,
        attachable_id: ticket_note.id)
      att.save
      template = create_document_template(primary_workspace, { 'restricted' => true })
      create_requested_document(template.id, rand(1..10), ticket_note.id, Catalog::RequestedItem.first&.id)
      get :show, params: { id: att.id }
      assert_response(302)
    end

    it 'should download requested document attachment with hr_data_management enabled when document template is restricted' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      agent.make_current
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket = create_ticket({
          status: 2,
          attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
          }
        })
      ticket_note = create_note({source: 7,
                                ticket_id: ticket.id,
                                body: Faker::Lorem.paragraph,
                                user_id: @agent.id,
                                })
      ticket_note.save_note
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Helpdesk::Note,
        attachable_id: ticket_note.id)
      att.save
      template = create_document_template(Workspace.primary_workspace, { 'restricted' => true })
      create_requested_document(template.id, rand(1..10), ticket_note.id, Catalog::RequestedItem.first&.id)
      get :show, params: { id: att.id }
      assert_response(302)
    end

    it 'should download requested document attachment with hr_data_management enabled' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      agent.make_current
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket = create_ticket({
          status: 2,
          attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
          }
        })
      ticket_note = create_note({source: 7,
                                ticket_id: ticket.id,
                                body: Faker::Lorem.paragraph,
                                user_id: @agent.id,
                                })
      ticket_note.save_note
      template = create_document_template(Workspace.primary_workspace)
      requested_doc = create_requested_document(template.id, rand(1..10), rand(1..10), Catalog::RequestedItem.first&.id)
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Catalog::RequestedDocument,
        attachable_id: requested_doc.id)
      att.save
      get :show, params: { id: att.id }
      assert_response(302)
    end

    it 'should not download requested document attachment when current user is nil with hr_data_management enabled' do
      allow_any_instance_of(described_class).to receive(:current_user).and_return(nil)
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      agent.make_current
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket = create_ticket({
          status: 2,
          attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
          }
        })
      ticket_note = create_note({source: 7,
                                ticket_id: ticket.id,
                                body: Faker::Lorem.paragraph,
                                user_id: @agent.id,
                                })
      ticket_note.save_note
      template = create_document_template(Workspace.primary_workspace, { 'restricted' => true })
      create_requested_document(template.id, User.current.id + 1, ticket_note.id, Catalog::RequestedItem.first&.id)
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Helpdesk::Note,
        attachable_id: ticket_note.id)
      att.save
      get :show, params: { id: att.id }
      assert_response(302)
    end

    it 'should download requested document attachment with hr_data_management enabled and should not have access to view the document' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      agent.make_current
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket = create_ticket({
          status: 2,
          attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
          }
        })
      ticket_note = create_note({source: 7,
                                ticket_id: ticket.id,
                                body: Faker::Lorem.paragraph,
                                user_id: @agent.id,
                                })
      ticket_note.save_note
      template = create_document_template(Workspace.primary_workspace)
      create_requested_document(template.id, User.current.id + 1, ticket_note.id, Catalog::RequestedItem.first&.id)
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Helpdesk::Note,
        attachable_id: ticket_note.id)
      att.save
      get :show, params: { id: att.id }
      assert_response(302)
      has_access = att.accessible?
      expect(has_access).to be_eql(false)
    end

    it 'should download requested document attachment with hr_data_management enabled and should not have access to view the document when document is restricted' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      agent.make_current
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket = create_ticket({
          status: 2,
          attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
          }
        })
      ticket_note = create_note({source: 7,
                                ticket_id: ticket.id,
                                body: Faker::Lorem.paragraph,
                                user_id: @agent.id,
                                })
      ticket_note.save_note
      template = create_document_template(Workspace.primary_workspace, { 'restricted' => true })
      create_requested_document(template.id, User.current.id + 1, ticket_note.id, Catalog::RequestedItem.first&.id)
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Helpdesk::Note,
        attachable_id: ticket_note.id)
      att.save
      get :show, params: { id: att.id }
      assert_response(302)
      has_access = att.accessible?
      expect(has_access).to be_eql(false)
    end

    it 'should download requested document attachment with hr_data_management enabled when requested for him' do
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      template = create_document_template(Workspace.primary_workspace, { 'restricted' => true })
      create_requested_document(template.id, User.current.id, rand(1..10), Catalog::RequestedItem.first&.id)
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Catalog::RequestedDocument,
        attachable_id: Catalog::RequestedDocument.last.id)
      att.save
      get :show, params: { id: att.id }
      assert_response(302)
    end

    it 'should download requested document attachment with hr_data_management enabled when requested for someone else' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[generate_view_docs generate_view_restricted_docs manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      agent.make_current
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket = create_ticket({
          status: 2,
          attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
          }
        })
      ticket_note = create_note({source: 7,
                                ticket_id: ticket.id,
                                body: Faker::Lorem.paragraph,
                                user_id: @agent.id,
                                })
      ticket_note.save_note
      template = create_document_template(primary_workspace)
      requested_doc = create_requested_document(template.id, rand(1..10), rand(1..10), Catalog::RequestedItem.first&.id)
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Catalog::RequestedDocument,
        attachable_id: requested_doc.id)
      att.save
      get :show, params: { id: att.id }
      assert_response(302)
      template2 = create_document_template(primary_workspace, { 'restricted' => true })
      requested_doc2 = create_requested_document(template2.id, rand(1..10), rand(1..10), Catalog::RequestedItem.first&.id)
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Catalog::RequestedDocument,
        attachable_id: requested_doc2.id)
      att.save
      get :show, params: { id: att.id }
      assert_response(302)
    end

    it 'should download requested document attachment with hr_data_management enabled when requested for someone else' do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[generate_view_docs generate_view_restricted_docs manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      agent.make_current
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      ticket = create_ticket({
          status: 2,
          attachments: {
            resource: file,
            description: Faker::Lorem.characters(number: 10)
          }
        })
      ticket_note = create_note({source: 7,
                                ticket_id: ticket.id,
                                body: Faker::Lorem.paragraph,
                                user_id: @agent.id,
                                })
      ticket_note.save_note
      template = create_document_template(primary_workspace)
      requested_doc = create_requested_document(template.id, rand(1..10), rand(1..10), Catalog::RequestedItem.first&.id)
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Catalog::RequestedDocument,
        attachable_id: requested_doc.id)
      att.save
      get :show, params: { id: att.id }
      assert_response(302)
      template2 = create_document_template(primary_workspace, { 'restricted' => true })
      requested_doc2 = create_requested_document(template2.id, rand(1..10), rand(1..10), Catalog::RequestedItem.first&.id)
      att = Account.current.attachments.build(content: file,
        description: Faker::Lorem.characters(number: 10) ,
        account_id: Account.current.id ,
        attachable_type: Catalog::RequestedDocument,
        attachable_id: requested_doc2.id)
      att.save
      get :show, params: { id: att.id }
      assert_response(302)
    end

  describe 'Approvals microservice cases' do
    context 'Ticket Attachment Cases' do
      def client_type
        Approvals::V1::Private::Client
      end

      def service_name
        :Private
      end

      def rpc_name
        :ViewPublicApproval
      end

      before(:each) do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      end

      it 'should show attachment in public approvals page' do
        file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
        ticket = create_ticket({ attachments: { resource: file, description: Faker::Lorem.characters(number: 10) } })
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: ticket.id, approvable_type: ticket.class.name }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        allow_any_instance_of(User).to receive(:agent?).and_return(false)
        get :show, params: { id: ticket.attachments.first.id, approval_token: 'test_token' }
        response.should be_redirect
      end

      it 'should not show ticket attachment in public approvals page for invalid access token' do
        file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
        ticket = create_ticket({ attachments: { resource: file, description: Faker::Lorem.characters(number: 10) } })
        allow_any_instance_of(User).to receive(:agent?).and_return(false)
        error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Invalid Approval Token', { 'error_attribute' => 'Invalid Approval Token' })
        GrpcMock.stub_request(rpc_endpoint).to_raise(error)
        get :show, params: { id: ticket.attachments.first.id, approval_token: 'test_token' }
        response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
      end

      it 'should not show ticket attachment in public approvals page if approval entry is empty' do
        file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
        ticket = create_ticket({ attachments: { resource: file, description: Faker::Lorem.characters(number: 10) } })
        allow_any_instance_of(User).to receive(:agent?).and_return(false)
        error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::INVALID_ARGUMENT, 'Invalid Approval Token', { 'error_attribute' => 'Invalid Approval Token' })
        GrpcMock.stub_request(rpc_endpoint).to_raise(error)
        get :show, params: { id: ticket.attachments.first.id, approval_token: 'test_token' }
        response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
      end

      it 'should not show change attachment in public approvals page for invalid access token' do
        file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
        change = create_change({ requester_id: @agent.id })
        change.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
        change.save
        allow_any_instance_of(Helpdesk::AttachmentsController).to receive(:current_user).and_return(nil)
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::NOT_FOUND, 'Invalid Approval Token', { 'error_attribute' => 'Invalid Approval Token' })
        GrpcMock.stub_request(rpc_endpoint).to_raise(error)
        get :show, params: { id: change.attachments.first.id, approval_token: 'test_token' }
        response.should redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
      end

      it 'should show attachment in change public approvals page' do
        file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
        change = create_change({ requester_id: @agent.id })
        change.attachments.build(content: file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
        change.save
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        mocked_response_hash = { "approval": scoped_approvals_microservice_base_response(options: { approvable_id: change.id, approvable_type: change.class.name }) }
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        get :show, params: { id: change.attachments.first.id, approval_token: 'test_token' }
        response.should be_redirect
      end
    end
  end
end
