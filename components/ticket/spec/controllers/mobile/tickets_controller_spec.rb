require_relative '../../spec_helper'

describe Mobile::TicketsController do
	include TicketHelper
	include MobileHelper
	include GroupHelper

  before do
    @account.reload
    @test_ticket = create_ticket({ :status => 2, :subject => "Sample subject" , :description => "Sample description"}, create_group(@account, {:name => "Tickets"}))
    @agent.make_current
    api_login
	end

	it "gets the ticket properties" do
		get :ticket_properties
		properties = ["email", "cc_emails", "subject", "ticket_type", "source", "status", "priority", "group_id", "responder_id", "description_html"]
		ticket_properties = json_response.map{ |ticket_field| ticket_field["ticket_field"]["field_name"] }
	  ticket_properties.should include_all(["email", "cc_emails", "subject", "ticket_type", "source", "status", "priority", "group_id", "responder_id", "description_html"]);
  end

  it "gets the ticket properties without alert in source" do
		get :ticket_properties
		source_choices = json_response.each do |ticket_field|
			ticket_field["ticket_field"]["choices"] if ticket_field["ticket_field"]["field_name"].eql?("source")
		end
	  source_choices.should_not include(["Alerts", 14])
  end


	it "returns an array" do
		get :load_reply_emails
		json_response.should be_an_instance_of(Array) 
	end

	it "attributes are valid" do
		get :load_reply_emails
		json_response.each do |support_email|
			support_email.count.should be_eql(2)
			support_email[0].should be_an_instance_of(Integer)
			support_email[1].should be_an_instance_of(String)
		end	
	end

	it "should get mobile_filter_count with agent filter set to false" do
	  @request.env["HTTP_ACCEPT"] = "application/json"
	  get :mobile_filter_count, {:agent_filter => false}
	  response_filters = json_response.keys
	  mobile_filters = [ "overdue", "due_today", "on_hold", "open", "new" ]
	  response_filters.should be_eql mobile_filters
	end

	it "should get_filtered_tickets" do
	  @request.env["HTTP_ACCEPT"] = "application/json"
	  get :get_filtered_tickets, {:agent_filter => true,:filter_name =>1}
	  json_response.should include("tickets","top_view")
	end

	it "should not get archived tickets filters" do
		@request.env["HTTP_ACCEPT"] = "application/json"
		allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
		get :get_filtered_tickets, {agent_filter: true, filter_name: 1}
		contains_archived_ticket_filter = json_response['top_view'].any? { |hash| hash['id'] == 'archived_tickets' }
		contains_archived_ticket_filter.should be_eql false
	end

	it "get_filtered_tickets with agent filter set to true" do
	  @request.env["HTTP_ACCEPT"] = "application/json"
	  get :get_filtered_tickets, {:agent_filter => true}
	  json_response.should include("tickets","top_view")
	end

	it "gets the ticket properties in esm enabled" do
    get :ticket_properties
    ticket_properties = json_response.map { |ticket_field| ticket_field["ticket_field"]["field_name"] }
    ticket_properties.should include_all(%w[email cc_emails subject ticket_type source status priority group_id responder_id description_html]);
  end
end
