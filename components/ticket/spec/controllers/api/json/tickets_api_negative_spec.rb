require_relative '../../../spec_helper'

RSpec.describe Helpdesk::TicketsController do
  include TicketHelper
  include APIAuthHelper

  before do
    @account.reload
    request.host = @account.full_domain
    http_login(@agent)
  end

  it "should create a ticket" do
    request.env["HTTP_ACCEPT"] = "application/json"
    @account.features.priority_matrix.destroy
  	post :create, params: {:helpdesk_ticket => {:subject => Faker::Lorem.words(number: 10).join(" "),
          :description => Faker::Lorem.paragraph,
          :requester_id => @agent.id,
          :email => Faker::Internet.email,
          :priority => "Lower" } }, :format => 'json', headers: { :content_type => 'application/json' }
    result = parse_json(response)
    expected = (response.status == 200 && result["errors"].first.join(" ").to_s == "priority should be a valid priority")
    expected.should be(true)
    # response.status.should eql(406)
  end

  it "should update a ticket" do
  	new_ticket = create_ticket({:status => 2})
  	put :update, params: { :helpdesk_ticket => {:status => 3, :priority => "Higher" }, :id => new_ticket.display_id }, format: :json, headers: { :content_type => 'application/json' }
    result = parse_json(response)
    expected = (response.status == 200 && result["errors"].first == "Priority should be a valid priority")
    expected.should be(true)
 	end

  it "should throw invalid domain error for an invalid request" do
    get :show, params: {:id => 1000000000 }, :format => 'json', headers: { :content_type => 'application/json' }
    result =  parse_json(response)
    result["errors"]["error"].should be_eql("Record Not Found")
  end
end
