require_relative '../../../spec_helper'

RSpec.describe Helpdesk::TicketsController do
  include TicketHelper
  include S3Helper
  include APIAuthHelper
  include MobileHelper
  include AttachmentHelper

  setup :activate_authlogic

  before do
    @account.reload
    request.host = @account.full_domain
    http_login(@agent)
    clear_json
    stub_s3_writes
  end

  def create_business_rule(option_params = {})
    Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
    @business_rule = Account.current.business_rules.new
    @business_rule.name = Faker::Lorem.words(number: 10).join(' ')
    @business_rule.description = Faker::Lorem.paragraph
    @business_rule.module_type = BusinessRules::Constants::MODULE_TYPE[:ticket]
    @business_rule.user_type = BusinessRules::Constants::USER_TYPE[:agent]
    @business_rule.form_type = 3
    @business_rule.rule_data = option_params[:rule_data] || { action_data: { action: [{ name: ["config_item_ids"], property: "mandate" }] }, condition_data: { all: nil } }
    @business_rule.state = 3
    @business_rule.flags = 13
    @business_rule.rule_type = 3
    @business_rule.position = 1
    @business_rule.save!
  end

  def destroy_business_rule
    @business_rule.destroy if @business_rule
    Account.current.features.business_rules.destroy if Account.current.business_rules_enabled?
  end

  it "should create a ticket" do
    post :create, params: ticket_params, :format => 'json', headers: { :content_type => 'application/json' }
    expect(response).to have_http_status(:success)
    expect(json_response['item']['helpdesk_ticket'].keys).to match_array(APIHelper::TICKET_ATTRIBS)
  end

  it "should not create a ticket when business rule violated" do
    create_business_rule
    post :create, params: ticket_params, format: 'json', headers: { content_type: 'application/json' }
    result = parse_json(response)
    expected = result['failure'] == true && result['errors'] == ['Business rules Business Rules Violated - Asset is required']
    expected.should be(true)
    destroy_business_rule
  end

  it "should create a ticket with resolved_at" do
    ticket_params = {:helpdesk_ticket => {:subject => Faker::Lorem.words(number: 10).join(" "),
              :description => Faker::Lorem.paragraph,
              :email => Faker::Internet.email,
              :status => 4,
              :created_at => "2012-07-02 17:00:00"},
              :format => 'json',
              :resolved_at => "2012-08-02 17:00:00"}
    post :create, params: ticket_params, headers: { :content_type => 'application/json' }
    expect(response).to have_http_status(:success)
    expect(json_response['item']['helpdesk_ticket'].keys).to match_array(APIHelper::TICKET_ATTRIBS)
  end

  it "should create a ticket with tags and response contain tags" do
    tag_params = {:tags => "exampletag1,exampletag2"}
    post :create, params: ticket_params.merge!({:helpdesk => tag_params}), format: :json, headers: { :content_type => 'application/json' }
    result =  parse_json(response)
    expected = (response.status == 200) && result['item']['helpdesk_ticket']['tags'][0]['name'] == "exampletag1" && result['item']['helpdesk_ticket']['tags'][1]['name'] == "exampletag2"
    expected.should be(true)
  end

  it "should create a ticket with closed_at" do
    ticket_params = { helpdesk_ticket: { subject: Faker::Lorem.words(number: 10).join(" "),
              description: Faker::Lorem.paragraph,
              email: Faker::Internet.email,
              status: 5 },
              :format => 'json',
              :closed_at => "2012-08-02 17:00:00"}
    post :create, params: ticket_params, headers: { :content_type => 'application/json' }
    expect(response).to have_http_status(:success)
    expect(json_response['item']['helpdesk_ticket'].keys).to match_array(APIHelper::TICKET_ATTRIBS)
  end

  it "should update a ticket" do
    new_ticket = create_ticket({:status => 2})
    put :update, format: 'json', params: { :helpdesk_ticket => {:status => 3, :priority => 2 },
                   :id=>new_ticket.display_id }, headers: { :content_type => 'application/json' }
    expect(response).to have_http_status(:success)
    expect(json_response['ticket'].keys).to match_array(APIHelper::TICKET_UPDATE_ATTRIBS)
  end

  it "should redirect to ticket when action is show" do
    allow_any_instance_of(User).to receive(:agent?).and_return(false)
    new_ticket = create_ticket({status: 2})
    get :show, format: 'json', params: { id: new_ticket.display_id }
    response.status.should be_eql(302)
  end

  it "should delete a ticket" do
    new_ticket = create_ticket({:status => 2})
    delete :destroy, format: 'json', params: { :id => new_ticket.display_id }
    response.status.should be_eql(200)
  end

  it "should restore a delete ticket" do
    new_ticket = create_ticket({:status => 2})
    delete :destroy, format: 'json', params: { :id => new_ticket.display_id }
    put :restore, format: 'json', params: {:id => new_ticket.display_id }
    response.status.should be_eql(200)
  end

  it "should assign a ticket to the agent" do
    new_ticket = create_ticket({:status => 2})
    new_agent = add_agent_to_account(@account, {:first_name => "testing2", :last_name => "lname", :email => Faker::Internet.email,
                                                :active => 1
                                              })
    put :assign, format: 'json', params: { :id => new_ticket.display_id,:responder_id => new_agent.user_id, }
    response.status.should be_eql(200)
  end

  it "agent should be able to pick a ticket " do
    new_ticket = create_ticket({:status => 2})
    put :pick_tickets, format: 'json', params: { :id => new_ticket.display_id }
    response.status.should be_eql(200)
  end

  it "should be able to close a ticket" do
    new_ticket = create_ticket({:status => 2})
    put :close_multiple, format: 'json', params: { :id => "multiple", :ids => [new_ticket.display_id] }
    expect(response).to have_http_status(:success)
    expect(json_response.first['ticket']['status_name']).to eq('Closed')
  end

  it "should show tickets as per the custom view filter" do
    new_ticket = create_ticket({:status => 2})
    get :index, format: 'json', params: { :filter=>'new_and_my_open' }
    response.status.should be_eql(200)
    result = parse_json(response)
    result.length.should be <= 30
  end

  it "should show all tickets pagination set to 30 tickets" do
    get :index, {:format => 'json'}
    response.status.should be_eql(200)
    result = parse_json(response)
    result.length.should be <= 30
  end

  it "should show tickets for the given email(user_ticket?)" do
    user = add_new_user(@account)
    requester_id = user.id
    email = user.email
    new_ticket = create_ticket({:status => 2,:requester_id => requester_id})
    get :user_ticket, format: 'json', params: { :email => email }
    response.status.should be_eql(200)
    result = parse_json(response)
    result.length.should be <= 30
  end

  it "should create a ticket with attachments" do
    stub_attachment_virus_check
    file = fixture_file_upload('/attachment.txt', 'plain/text', :binary)
    allow(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
    post :create, format: 'xml', params: ticket_params(file)
    expect(response).to be_successful
  end

  it "should not create attachments with invalid file extension" do
    begin
      stub_attachment_virus_check
      whitelist_attachment_extension(['.jpg'])
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      post :create, format: 'json', params: ticket_params(file)
      result = parse_json(response)
      expect(result["errors"]["attachments"]).to eq(["is invalid"])
    ensure
      clear_whitelist_attachment_extension
    end
  end

  it "should create attachments with valid file extension" do
    begin
      allow(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
      stub_attachment_virus_check
      whitelist_attachment_extension(['.txt'])
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      post :create, format: 'xml', params: ticket_params(file)
      expect(response.status).to eq 201
    ensure
      clear_whitelist_attachment_extension
    end
  end


  def ticket_params(file = nil)
    params = {:subject => Faker::Lorem.words(number: 10).join(" "),
              :description => Faker::Lorem.paragraph,
              :email => Faker::Internet.email}
    params.merge!({:attachments => [{:resource => file}] }) unless file.nil?
    {:helpdesk_ticket => params}
  end
end
