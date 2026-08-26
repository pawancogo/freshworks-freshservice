require 'spec_helper'

RSpec.describe Itil::RequestersController do
  include APIAuthHelper

  before(:each) do
    request.host = @account.full_domain
    http_login(@agent)
  end
  
  it "should not update a requester with an existing/duplicate email" do
		first_requester = add_new_user(@account,{})
		dup_email = first_requester.email
		second_requester = add_new_user(@account,{})
		put :update, params: {:id => second_requester.id, :user=>{:email => dup_email }}, format: :json, headers: { content_type: 'application/json' }
		error_status?(response.status).should be_truthy
  end

  it "should not convert requester to agent if agent limit exceeds" do
    state =  @account.subscription[:state]
    agent_limit = @account.subscription[:agent_limit]
    @account.subscription.update_column(:state, "active")
    @account.subscription.update_column(:agent_limit, @account.full_time_agents.count)
    requester = add_new_user(@account,{})   
    put :make_agent, params: { id: requester.id }, format: :json 
    bad_request_status?(response.status).should be true
    @account.subscription.update_column(:state, state)
    @account.subscription.update_column(:agent_limit, agent_limit)
  end  

  it "should not make agent as agent again" do
    requester = add_new_user(@account,{})   
    put :make_agent, params: { id: requester.id }, format: :json
    put :make_agent, params: { id: requester.id }, format: :json
    record_not_found_status?(response.status).should be_truthy
  end
 
  it "should not convert requester to agent if requester doesn't have email" do
    requester = add_new_user_without_email(@account,{})
    requester.email = nil
    requester.save
    put :make_agent, format: :json, params: { id: requester.id }
    bad_request_status?(response.status).should be true
  end

  def record_not_found_status?(status)
     status == 404
  end

  def error_status?(status)
    status == 422
  end

  def bad_request_status?(status)
    status == 400
  end
end