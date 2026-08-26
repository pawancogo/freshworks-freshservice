# NOTE: SURE TO FAIL WHEN CONFIG IN JIRA ACCOUNT CHANGES.
# IN JIRA DASHBOARD, MAKE ALL THE MANDATORY FIELDS -> OPTIONAL FOR THE TESTS TO PASS

require 'spec_helper'

RSpec.describe Integrations::JiraIssueController do
  include TicketHelper
  include Redis::RedisKeys
  include Redis::IntegrationsRedis
  include GroupHelper
  include HashUtil

  setup :activate_authlogic

  before do
    @agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @application = FactoryBot.build(:application, :name => "jira",
                                    :display_name => "jira",
                                    :listing_order => 5,
                                    :options => {},
                                    :application_type => "jira")
    @application.save(validate: false)
    @installed_application = FactoryBot.build(:installed_application, 
      "application_id" => @application.id,
      "account_id" => @account.id, 
      "configs" => { :inputs => { 
      "title" => "Atlassian Jira", 
      "domain" => "https://freshbugs.atlassian.net",
      "username" => "admin@freshbugs.com",
      "jira_note" => "rspec Testing Ticket",
      "jira_status_sync" => "add_status_as_private_note_in_fd",
      "password" => "abcd",
      "auth_key" => digest_hash("https://freshbugs.atlassian.net"+Time.now.to_s),
      "customFieldId" => "customfield_10030" } }
      )
    @installed_application.save(validate: false)
    allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:set_priority_matrix).and_return(true)
  end

  before(:each) do
    log_in(@agent)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:decrypt).and_raise(OpenSSL::PKey::RSAError, "padding check failed")
    @ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "Tickets"}))
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
  end

  it "should throw exception on create" do# failing in master
    post :create
    expected_response = '{"errorMessages":["Error exporting ticket to jira issue"]}'
    response.body.should eql expected_response
  end

  it "should throw exception on update" do# failing in master
    post :update# where is id
    expected_response = '{"errorMessages":["Error linking the ticket to the jira issue"]}'
    response.body.should eql expected_response
  end

  it "should throw exception on unlink" do# failing in master
    post :unlink
    expected_response = '{"errorMessages":["Error unlinking the ticket from the jira issue"]}'
    response.body.should eql expected_response
  end

  it "should throw exception on destroy" do# failing in master
    post :destroy# where is id
    expected_response = '{"errorMessages":["Error unlinking the ticket from the jira issue"]}'
    response.body.should eql expected_response
  end

  it "should throw exception on fetch_jira_projects_issues" do# failing in master
    post :fetch_jira_projects_issues
    expected_response = '{"errorMessages":["Unable to fetch Projects and issues"]}'
    response.body.should eql expected_response
  end

  it "should throw unauthorized access on notify with invalid params" do
    post :notify
    response.body.should eql "Unauthorized Access"
  end

end