# NOTE: SURE TO FAIL WHEN CONFIG IN JIRA ACCOUNT CHANGES.
# IN JIRA DASHBOARD, MAKE ALL THE MANDATORY FIELDS -> OPTIONAL FOR THE TESTS TO PASS

# Integrations::JiraIssueController - this Controller is going to be deprecated soon after
# V2 controller - https://github.com/freshdesk/itildesk/pull/9253 is deployed, hence skipping all cases.

require 'spec_helper'

RSpec.describe Integrations::JiraIssueController do
  include TicketHelper
  include Redis::RedisKeys
  include Redis::IntegrationsRedis
  include GroupHelper
  include JiraHelper
  include AttachmentHelper

  let(:mock_attachment_instance) { Object.new.extend(Integrations::AttachmentsHelper) }

  setup :activate_authlogic

  before do
    @agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @installed_application = create_installed_application(@account)
    allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
  end

  before(:each) do
    log_in(@agent)
    @ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "Tickets"}))
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
  end

  it "fetches jira projects issues" do
    skip()
    post :fetch_jira_projects_issues
    response.body.should =~ /res_projects/
  end

  it "should create new issue in jira and insert into integrated resources (create)" do
    skip()
    post :create, create_params
    ir = Integrations::IntegratedResource.find_by(local_integratable_id: @ticket.id)
    ir.should_not be_nil
  end

  it "should create a note with attachment in jira" do
    file = create_sample_attachment
    description = "<div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='#{file.id}'>"
    response = mock_attachment_instance.resolve_inline_attachments(description)
    response.should eql 'Adding attachment for jira. '
  end

  it 'should get all the 20 attachments from a note' do
    description = "<div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='12345'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='7654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='65432'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='87654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='098765'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='234567'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='0987654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='987654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='765654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='98764'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='876543'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='234565'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='345654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='98654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='2345654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='9845654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='875454'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='345434'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='85653433'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='345654545'>"
    inline_image_array = mock_attachment_instance.send(:get_all_inline_images, description)
    expect(inline_image_array.length).to eq(20)
  end

  it 'should get all the 50 attachments from a note' do
    description = "<div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='12345'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='7654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='65432'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='87654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='098765'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='234567'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='0987654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='987654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='765654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='98764'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='876543'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='234565'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='345654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='98654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='2345654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='9845654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='875454'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='345434'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='85653433'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='345654545'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='12345'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='7654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='65432'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='87654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='098765'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='234567'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='0987654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='987654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='765654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='98764'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='876543'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='234565'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='345654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='98654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='2345654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='9845654'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='875454'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='345434'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='85653433'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='345654545'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='12345'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='12345'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='12345'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='12345'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='12345'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='12345'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='12345'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='12345'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='12345'><br><div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;' data-id='12345'><br>"
    inline_image_array = mock_attachment_instance.send(:get_all_inline_images, description)
    expect(inline_image_array.length).to eq(50)
  end

  it 'should fail with attack string' do
    description = '}%r{<imgi' * (13107) + '}'
    allow(Timeout).to receive(:timeout).and_raise(Timeout::Error)
    expect(Rails.logger).to receive(:error).with(anything)
    mock_attachment_instance.send(:get_all_inline_images, description)
  end

  it "should not create a note with attachment if attachment type is invalid" do
    description = "<div>Adding attachment for jira. <img src='http://localhost.freshservice-dev.com:3000/inline/attachment?token=eyJ0' style='width: auto;'>"
    response = mock_attachment_instance.resolve_inline_attachments(description)
    response.should eql 'Adding attachment for jira. '
  end

  it "should delete integrated resources (unlink)" do
    skip()
    post :create, create_params
    integrated_resource = Integrations::IntegratedResource.find_by(local_integratable_id: @ticket.id)
    post :unlink, unlink_params(integrated_resource)
    ir = Integrations::IntegratedResource.find_by(remote_integratable_id: integrated_resource.remote_integratable_id)
    ir.should be_nil
    response.body.should eql '{"status":"success"}'
  end

  it "should insert into integrated resources (update)" do
    skip()
    post :create, create_params
    integrated_resource = Integrations::IntegratedResource.find_by(local_integratable_id: @ticket.id)
    post :unlink, unlink_params(integrated_resource)
    post :update, update_params(integrated_resource)
    ir = Integrations::IntegratedResource.find_by(remote_integratable_id: integrated_resource.remote_integratable_id)
    ir.should_not be_nil
  end

  it "should notify the events and create new user and add activity for status change" do
    skip()
    post :create, create_params
    integrated_resource = Integrations::IntegratedResource.find_by(local_integratable_id: @ticket.id)
    post :notify, notify_params(integrated_resource)
    user = User.find_by(email: @installed_application.configs_username)
    user.should_not be_nil
  end

  it "should delete all integrated resources of remote key (destroy)" do
    skip()
    post :create, create_params
    integrated_resource = Integrations::IntegratedResource.find_by(local_integratable_id: @ticket.id)
    post :destroy, { "remote_integratable_id" => integrated_resource.remote_integratable_id }
    ir = Integrations::IntegratedResource.find_by(remote_integratable_id: integrated_resource.remote_integratable_id)
    ir.should be_nil
  end

  it "remove notification redis key" do
    skip()
    post :create, create_params
    integrated_resource = Integrations::IntegratedResource.find_by(local_integratable_id: @ticket.id)
    redis_key = INTEGRATIONS_JIRA_NOTIFICATION % { account_id: @account.id,
                local_integratable_id: integrated_resource.local_integratable_id,
                remote_integratable_id: integrated_resource.remote_integratable_id }
    set_integ_redis_key(redis_key, controller.params)
    webhook_object = Integrations::JiraWebhook.new(notify_params(integrated_resource))
    allow_any_instance_of(Integrations::JiraWebhook).to receive(:parse_jira_webhook).and_return(webhook_object)
    post :notify, notify_params(integrated_resource)
    get_integ_redis_key(redis_key).should be_nil
  end

  it "should get status from jira" do
    skip()
    @account.add_feature(:itil_modules)
    post :get_status, {options: {"password" => ""}}
    json[:fields][:jira_status].size.should_not eql(0)
    json[:fields][:problem_status].size.should_not eql(0)
    json[:fields][:change_status].size.should_not eql(0)
    json[:fields][:release_status].size.should_not eql(0)
    json[:fields][:ticket_status].size.should_not eql(0)
  end

  it "should get jira status if itil module feature disabled for account" do
    skip()
    @account.remove_feature(:itil_modules)
    post :get_status, {options: {"password" => ""}}
    json[:fields][:jira_status].size.should_not eql(0)
    json[:fields][:problem_status].size.should eql(0)
    json[:fields][:change_status].size.should eql(0)
    json[:fields][:release_status].size.should eql(0)
    json[:fields][:ticket_status].size.should_not eql(0)
    @account.add_feature(:itil_modules)
  end

  context 'JiraWebhook - Ticket integration with ticket archival feature ' do

    before do
      allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
      ticket = create_ticket({ status: 5}, create_group(@account, {name: "Tickets"}))
      @integrated_resource = FactoryBot.build(:integrated_resource, installed_application_id: @installed_application.id,
                      remote_integratable_id: 'AIS-1073', local_integratable_id: ticket.id,
                      local_integratable_type: 'Helpdesk::Ticket', account_id: @account.id)
      @integrated_resource.save!
      Archive::TicketWorker.new.perform(ticket_id: ticket.id)
    end

    it "should not add note to archived ticket when comment is added in jira issue" do
      post :notify, params: notify_params(@integrated_resource)
      response.body.should eql "You can't perform this action on an archived ticket"
    end

    it "should not notify the events and create new user and add activity for status change for an archived ticket" do
      post :notify, params: notify_params(@integrated_resource)
      user = User.find_by(email: @installed_application.configs_username)
      user.should be_nil
      response.body.should eql "You can't perform this action on an archived ticket"
    end

     it "should add note ticket when comment is added in jira issue in flag disabled scenario" do
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(false)
      post :notify, params: notify_params(@integrated_resource)
      expect(response.status).to eq(200)
    end
  end

  context 'JiraWebhook - Ticket integration' do

    before do
      allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(false)
      allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(false)
      ticket = create_ticket({ status: 5}, create_group(@account, {name: "Tickets"}))
      @integrated_resource = FactoryBot.build(:integrated_resource, installed_application_id: @installed_application.id,
                      remote_integratable_id: 'AIS-1073', local_integratable_id: ticket.id,
                      local_integratable_type: 'Helpdesk::Ticket', account_id: @account.id)
      @integrated_resource.save!
    end

     it "should add note ticket when comment is added in jira issue" do
      stub_const('Integrations::JiraWorker::JIRA_TIMEOUT', 100000)
      Sidekiq::Testing.inline! do
        post :notify, params: notify_params(@integrated_resource)
      end
      expect(response.status).to eq(200)
    end
  end
  context 'Jirs Issue' do
    before do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      @agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
      @installed_application = create_installed_application(@account)
      @ticket = create_ticket({ status: 5}, create_group(@account, {name: 'Tickets'}))
      @note = @ticket.notes.build({ note_body_attributes: { body: Faker::Lorem.sentence} , source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:email], user_id: @agent.id})
      @note.save!
      @integrated_resource = FactoryBot.build(:integrated_resource, installed_application_id: @installed_application.id, remote_integratable_id: 'AIS-1073', local_integratable_id: @ticket.id, local_integratable_type: 'Helpdesk::Ticket', account_id: @account.id)
      @integrated_resource.save!
    end
    it 'should update the new desc in jira ticket' do
      allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return({status: 200})
      expect(Integrations::JiraIssue.new(@installed_application).update_desc({localIssue_data: 'asdkfj', remote_key: 'aksdjfkk'}, @ticket)).to be_nil
    end
    it 'should push existing notes to jira' do
      allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return({status: 200})
      expect(Integrations::JiraIssue.new(@installed_application).push_existing_notes_to_jira(@integrated_resource.id, @ticket)).not_to be_nil
    end
  end

  describe '(create, update, unlink, destroy, get_status)' do

    let(:integrated_resource) { FactoryBot.build(:integrated_resource, installed_application_id: @installed_application.id, remote_integratable_id: 'AIS-1073', local_integratable_id: @ticket.id, local_integratable_type: 'Helpdesk::Ticket', account_id: @account.id) }

    context '#create' do
      it 'calls create_issue and renders the response' do
        allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return({status: 200})
        post :create, params: create_params
        expect(response.status).to eq(200)
      end
    end

    context '#update' do
      it 'calls update_issue and renders the response' do
        allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return({status: 200})
        post :update, params: update_params(integrated_resource)
        expect(response.status).to eq(200)
      end
    end

    context '#unlink' do
      it 'calls unlink_issue and renders the response' do
        allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return({status: 200})
        post :unlink, params: unlink_params(integrated_resource)
        expect(response.status).to eq(200)
      end
    end

    context '#destroy' do
      it 'calls destroy_issue and renders the response' do
        allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return({status: 200})
        post :destroy, params: { 'remote_integratable_id' => integrated_resource.remote_integratable_id }
        expect(response.status).to eq(200)
      end
    end

    context '#get_status' do
      it 'fetches the status from Jira and renders the response' do
        allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return({status: 200, fields: {jira_status: ['Open'], ticket_status: ['Closed']}})
        post :get_status, params: { options: { 'password' => '' } }
        expect(response.status).to eq(200)
      end

      it 'fetches the status from Jira and renders the response when itil_modules in disabled' do
        @account.remove_feature(:itil_modules)
        allow_any_instance_of(Integrations::JiraIssue).to receive(:make_rest_call).and_return({status: 200, fields: {jira_status: ['Open'], ticket_status: ['Closed']}})
        post :get_status, params: { options: { 'password' => '' } }
        expect(response.status).to eq(200)
      end
    end
  end
end
