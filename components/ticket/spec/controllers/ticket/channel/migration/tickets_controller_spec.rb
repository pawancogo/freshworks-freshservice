require Rails.root.join('components/ticket/spec/spec_helper.rb')

module Ticket::Channel::Migration
  RSpec.describe TicketsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::GroupsTestHelper)
    before { setup }
    def requester
      user = (User.where("id != #{@agent.id} and helpdesk_agent = false and deleted = 0 and blocked = 0").first or add_new_user(@account))
      user
    end
    def ticket_params_hash
      cc_emails = [Faker::Internet.email, Faker::Internet.email]
      subject = Faker::Lorem.words(number: 10).join(" ")
      description = Faker::Lorem.paragraph
      email = Faker::Internet.email
      type = "Incident"
      tags = [Faker::Name.name, Faker::Name.name]
      import_id = rand((1..1000))
      @create_group ||= create_group_with_agents(@account, :agent_list => ([@agent.id]))
      params_hash = { :email => email, :cc_emails => cc_emails, :description => description, :subject => subject, :priority => 2, :status => 3, :type => "Incident", :responder_id => @agent.id, :source => 1, :tags => tags, :due_by => 14.days.since.iso8601, :fr_due_by => 1.days.since.iso8601, :group_id => @create_group.id, :import_id => import_id, :created_at => 20.days.ago.iso8601 }
      params_hash
    end
    def wrap_cname(params = {})
      { :ticket => params }
    end
    it("create ticket with import id") do
      params = ticket_params_hash
      post(:create, construct_params({}, params))
      result = parse_response(@response.body)
      assert_response(201)
    end
    it("create ticket without created at") do
      params = ticket_params_hash
      params.delete(:created_at)
      post(:create, construct_params({}, params))
      result = parse_response(@response.body)
      result["description"].eql?("Validation failed")
    end
    it("create ticket with gt created at") do
      params = ticket_params_hash
      params[:created_at] = 14.days.since.iso8601
      post(:create, construct_params({}, params))
      result = parse_response(@response.body)
      result["description"].eql?("Validation failed")
    end
    it("create ticket without pending status") do
      params = ticket_params_hash
      params[:pending_since] = 1.day.ago.iso8601
      params[:status] = 2
      post(:create, construct_params({}, params))
      result = parse_response(@response.body)
      result["description"].eql?("Validation failed")
    end
    it("create ticket with pending status") do
      params = ticket_params_hash
      params[:pending_since] = 1.day.ago.iso8601
      post(:create, construct_params({}, params))
      result = parse_response(@response.body)
      assert_response(201)
    end
    it("create ticket with resolved status") do
      params = ticket_params_hash
      params[:resolved_at] = 1.day.ago.iso8601
      params[:status] = 4
      post(:create, construct_params({}, params))
      result = parse_response(@response.body)
      assert_response(201)
    end
    it("create ticket without resolved status") do
      params = ticket_params_hash
      params[:resolved_at] = 1.day.ago.iso8601
      params[:status] = 2
      post(:create, construct_params({}, params))
      result = parse_response(@response.body)
      result["description"].eql?("Validation failed")
    end
    it("create ticket with closed status") do
      params = ticket_params_hash
      params[:closed_at] = 1.day.ago.iso8601
      params[:status] = 5
      post(:create, construct_params({}, params))
      result = parse_response(@response.body)
      assert_response(201)
    end
    it("create ticket without closed status") do
      params = ticket_params_hash
      params[:closed_at] = 1.day.ago.iso8601
      post(:create, construct_params({}, params))
      result = parse_response(@response.body)
      result["description"].eql?("Validation failed")
    end
    it("create ticket with updated at") do
      params = ticket_params_hash
      params[:updated_at] = 1.day.ago.iso8601
      post(:create, construct_params({}, params))
      result = parse_response(@response.body)
      assert_response(201)
    end
    it("create ticket with gt updated at") do
      params = ticket_params_hash
      params[:updated_at] = 14.days.since.iso8601
      post(:create, construct_params({}, params))
      result = parse_response(@response.body)
      result["description"].eql?("Validation failed")
    end
  end
end
