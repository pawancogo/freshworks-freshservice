require Rails.root.join('components/ticket/spec/spec_helper.rb')

module Ticket::Channel
  RSpec.describe ConversationsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::ServiceBot::AuthHelper)
    include(::ServiceBot::ServiceBotHelper)
    include(::Ticket::TicketsTestHelper)
    before do
      setup
      stub_private_api
      @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
    end
    def request_params
      { :version => "_", :format => :json }
    end
    def create_note_params_hash
      { :body => Faker::Lorem.paragraph, :private => true }
    end
    def reply_note_params_hash
      { :body => Faker::Lorem.paragraph, :cc_emails => ([Faker::Internet.email, Faker::Internet.email]) }
    end
    it("create agent private note") do
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST))
      set_run_as_user(agent_with_manage_ticket_privilege.email)
      params = { :id => ticket.display_id }.merge(create_note_params_hash)
      post(:create, construct_params(params))
      assert_response(201)
      expect(ticket.notes.first.body).to(be_truthy)
    end
    it("create agent public note") do
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST))
      set_run_as_user(agent_with_reply_privilege.email)
      params = { :id => ticket.display_id }.merge(create_note_params_hash)
      post(:create, construct_params(params.merge(:private => false)))
      assert_response(201)
      expect(ticket.notes.first.body).to(be_truthy)
    end
    it("create without ticket privilege") do
      set_run_as_user(agent_with_no_privilege.email)
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST))
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      expect_any_instance_of(User).to receive(:has_ticket_permission?).at_most(:once)
      params = { :id => ticket.display_id }.merge(create_note_params_hash)
      post(:create, construct_params(params))

      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("requester with no virtual agent feature") do
      allow_any_instance_of(Account).to receive(:features_any?).with([:virtual_agent]).and_return(false)
      user = user_requester_scope
      ticket = create_ticket( ticket_type: (TicketConstants::SERVICE_REQUEST), requester_id: user.id)
      set_run_as_user(user.email)
      params = { :id => ticket.display_id }.merge(create_note_params_hash)
      post(:create, construct_params(params))
      assert_response(403)
      match_json(request_error_pattern(:non_enterprise_requesters))
    end
    it("create requester private note") do
      user = user_requester_scope
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST), :requester_id => user.id)
      Account.current.features.virtual_agent.create
      set_run_as_user(user.email)
      params = { :id => ticket.display_id }.merge(create_note_params_hash)
      post(:create, construct_params(params))
      Account.current.features.virtual_agent.destroy
      assert_response(403)
      match_json(request_error_pattern(:request_invalid))
    end
    it("create requester public note") do
      user = user_requester_scope
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST), :requester_id => user.id)
      Account.current.features.virtual_agent.create
      set_run_as_user(user.email)
      params = { :id => ticket.display_id }.merge(create_note_params_hash)
      post(:create, construct_params(params.merge(:private => false)))
      Account.current.features.virtual_agent.destroy
      assert_response(201)
      expect(ticket.notes.first.body).to(be_truthy)
    end
    it("create for deleted ticket") do
      set_run_as_user(agent_with_manage_ticket_privilege.email)
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST))
      ticket.deleted = true
      ticket.save!
      params = { :id => ticket.display_id }.merge(create_note_params_hash)
      post(:create, construct_params(params))
      assert_response(404)
    end
    it("create email format invalid") do
      user = user_requester_scope
      set_run_as_user(user.email)
      params_hash = { :notify_emails => (["test@"]), :private => "test", :attachments => "test", :body => Faker::Lorem.paragraph }
      ticket = create_ticket( ticket_type: (TicketConstants::SERVICE_REQUEST), requester_id: user.id)
      post(:create, construct_params({ :id => ticket.display_id }.merge(params_hash)))
      match_json([bad_request_error_pattern_with_nested_field("notify_emails", [0], :invalid_format, :accepted => "valid email address"), bad_request_error_pattern("private", :datatype_mismatch, :expected_data_type => "Boolean", :prepend_msg => :input_received, :given_data_type => (String)), bad_request_error_pattern("attachments", :datatype_mismatch, :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (String))])
      assert_response(400)
    end
    it("reply") do
      set_run_as_user(agent_with_reply_privilege.email)
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST))
      params_hash = reply_note_params_hash
      post(:reply, construct_params({ :id => ticket.display_id }.merge(params_hash)))
      expect(ticket.notes.first.body).to(be_truthy)
      assert_response(201)
    end
    it("reply without ticket permission") do
      set_run_as_user(agent_with_no_privilege.email)
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST))
      allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(false))
      post(:reply, construct_params({ :id => ticket.display_id }.merge(reply_note_params_hash)))

      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("reply without user privilege") do
      ticket = create_ticket(:ticket_type => (TicketConstants::INCIDENT))
      set_run_as_user(agent_with_manage_ticket_privilege.email)
      post(:reply, construct_params({ :id => ticket.display_id }.merge(reply_note_params_hash)))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("reply with nil array fields") do
      set_run_as_user(agent_with_reply_privilege.email)
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST))
      params_hash = reply_note_params_hash.merge(:cc_emails => ([]), :bcc_emails => ([]), :attachments => ([]))
      post(:reply, construct_params({ :id => ticket.display_id }.merge(params_hash)))
      expect(ticket.notes.first.body).to(be_truthy)
      assert_response(201)
    end
    it("reply datatype invalid") do
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST))
      params_hash = { :cc_emails => "test", :attachments => "test", :bcc_emails => (["test#"]), :body => Faker::Lorem.paragraph }
      post(:reply, construct_params({ :id => ticket.display_id }.merge(params_hash)))
      assert_response(400)
      match_json([bad_request_error_pattern("cc_emails", :datatype_mismatch, :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (String)), bad_request_error_pattern("attachments", :datatype_mismatch, :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (String)), bad_request_error_pattern_with_nested_field("bcc_emails", [0], :invalid_format, :accepted => "valid email address")])
    end
    it("reply extra params") do
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST))
      params_hash = { :body_html => "test", :junk => "test" }
      post(:reply, construct_params({ :id => ticket.display_id }.merge(params_hash)))
      assert_response(400)
      match_json([bad_request_error_pattern("junk", :invalid_field), bad_request_error_pattern("body_html", :invalid_field)])
    end
    it("reply requester scope") do
      user = user_requester_scope
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST), :requester_id => user.id)
      Account.current.features.virtual_agent.create
      set_run_as_user(user.email)
      params = { :id => ticket.display_id }.merge(reply_note_params_hash)
      post(:reply, construct_params(params))
      Account.current.features.virtual_agent.destroy
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("reply for deleted ticket") do
      set_run_as_user(agent_with_manage_ticket_privilege.email)
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST))
      ticket.deleted = true
      ticket.save!
      post(:reply, construct_params({ :id => ticket.display_id }.merge(reply_note_params_hash)))
      assert_response(404)
    end
  end
end
