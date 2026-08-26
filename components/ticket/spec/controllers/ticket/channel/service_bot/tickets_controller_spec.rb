require Rails.root.join('components/ticket/spec/spec_helper.rb')

module Ticket::Channel::ServiceBot
  RSpec.describe TicketsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(JsonPattern)
    include(ServiceBot::AuthHelper)
    include(ServiceBot::ServiceBotHelper)
    include(Ticket::TicketsTestHelper)
    include WorkspaceHelper

    before do
      setup
      stub_private_api
      @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
      @account.features.virtual_agent.create
    end
    def request_params
      { :version => "_", :format => :json }
    end
    def update_params(ticket_display_id)
      { :id => ticket_display_id, :subject => "Ticket Subject", :description => "Ticket description", :status => (::Ticket::TicketField::TicketStatus::PENDING) }
    end
    def create_params(email:)
      { :priority => 2, :email => email, :subject => "Ticket Subject", :description => "Ticket description", :status => (::Ticket::TicketField::TicketStatus::PENDING) }
    end
    it("ticket list") do
      index_keys = ["domain", "helpdesk_agent", "tickets", "privilege"]
      user_email = agent_with_manage_ticket_privilege.email
      set_run_as_user(user_email)
      get(:index, controller_params)
      assert_response(200)
      expect(index_keys).to(eq(JSON.parse(response.body).keys))
    end
    it("ticket list user with no privilege") do
      set_run_as_user(agent_with_no_privilege.email)
      get(:index, controller_params)
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("ticket list requester user scope") do
      index_keys = ["domain", "helpdesk_agent", "tickets"]
      user_email = user_requester_scope
      Account.current.features.virtual_agent.create
      set_run_as_user(user_email)
      get(:index, controller_params)
      Account.current.features.virtual_agent.destroy
      assert_response(200)
      expect(index_keys).to(eq(JSON.parse(response.body).keys))
    end

    context 'filter tickets' do
      it 'filters tickets by priority, status, group_id with AND/OR and returns paginated results', testID: %w[TC-61813526 TC-61813525 TC-61813533 TC-61813534 TC-61813543] do
        agent = agent_with_manage_ticket_privilege
        set_run_as_user(agent.email)
        query = '"priority:3 OR priority:4 AND status:2"'
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([])
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:total_entries).and_return(30)
        get(:filter, controller_params(query: query, page: 1, per_page: 30))
        assert_response(200)
        parsed = JSON.parse(response.body)
        expect(parsed.keys).to include('domain', 'helpdesk_agent', 'tickets', 'total', 'privilege')
        expect(parsed['helpdesk_agent']).to eq(true)
        expect(parsed['total']).to eq(30)
      end

      it 'filters tickets by combined status, priority OR, and requester_id for agent', testID: %w[TC-61813527 TC-61813528 TC-61813529 TC-61813541 TC-61813542] do
        agent = agent_with_manage_ticket_privilege
        requester = user_requester_scope
        ticket = create_ticket(requester_id: requester.id, responder_id: agent.id, status: 2, priority: 3)
        set_run_as_user(agent.email)
        query = "\"priority:3 OR priority:4 AND status:2 AND requester_id:#{requester.id}\""
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([ticket])
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:total_entries).and_return(1)
        get(:filter, controller_params(query: query))
        assert_response(200)
        parsed = JSON.parse(response.body)
        expect(parsed.keys).to include('domain', 'helpdesk_agent', 'tickets', 'total', 'privilege')
        expect(parsed['helpdesk_agent']).to eq(true)
        expect(parsed['tickets'].first['id']).to eq(ticket.display_id)
        expect(parsed['total']).to eq(1)
      ensure
        ticket&.destroy
      end

      it 'filters tickets by status and priority with OR for requester', testID: %w[TC-61813530 TC-61813531 TC-61813532 TC-61813540] do
        requester = user_requester_scope
        ticket = create_ticket(requester_id: requester.id, status: 2, priority: 3)
        Account.current.features.virtual_agent.create
        set_run_as_user(requester.email)
        query = '"status:2 OR priority:3 AND impact:1 AND workspace_id: 2"'
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([ticket])
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:total_entries).and_return(1)
        get(:filter, controller_params(query: query))
        Account.current.features.virtual_agent.destroy
        assert_response(200)
        parsed = JSON.parse(response.body)
        expect(parsed.keys).to include('domain', 'helpdesk_agent', 'tickets', 'total')
        expect(parsed['tickets'].first['id']).to eq(ticket.display_id)
        expect(parsed['helpdesk_agent']).to eq(false)
        expect(parsed['total']).to eq(1)
      ensure
        ticket&.destroy
      end

      it 'does not append agent workspace scope via workspace_permission for a requester' do
        requester = user_requester_scope
        Account.current.features.virtual_agent.create
        set_run_as_user(requester.email)
        query = '"status:2 AND requester_id:123"'
        expect(controller).not_to receive(:workspace_permission)
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([])
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:total_entries).and_return(0)
        get(:filter, controller_params(query: query))
        Account.current.features.virtual_agent.destroy
        assert_response(200)
      end

      it 'appends agent workspace scope via workspace_permission for an agent' do
        agent = agent_with_manage_ticket_privilege
        set_run_as_user(agent.email)
        query = '"status:2"'
        expect(controller).to receive(:workspace_permission).with('ticket').and_call_original
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([])
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:total_entries).and_return(0)
        get(:filter, controller_params(query: query))
        assert_response(200)
      end

      it 'returns empty result set with proper structure when no tickets match filter', testID: %w[TC-61813535 TC-61813538 TC-61813539] do
        agent = agent_with_manage_ticket_privilege
        set_run_as_user(agent.email)
        query = '"status:2 AND priority:1"'
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([])
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:total_entries).and_return(0)
        get(:filter, controller_params(query: query))
        assert_response(200)
        parsed = JSON.parse(response.body)
        expect(parsed.keys).to include('domain', 'helpdesk_agent', 'tickets', 'total', 'privilege')
        expect(parsed['tickets']).to eq([])
        expect(parsed['total']).to eq(0)
      end

      it 'returns 400 with validation errors when invalid/unsupported field or invalid status/priority is used in query', testID: %w[TC-61813535 TC-61813536 TC-61813537 ] do
        agent = agent_with_manage_ticket_privilege
        set_run_as_user(agent.email)
        query = '"invalid_field:2 OR status:999 OR priority:99"'
        get(:filter, controller_params(query: query))
        assert_response(400)
        parsed = JSON.parse(response.body)
        expect(parsed).to have_key('errors')
        expect(parsed['errors']).to be_an(Array)
        valid_error_fields = /status|workspace_id|priority|invalid_field|query|field/
        expect(parsed['errors'].any? { |e| e['field'].to_s.match?(valid_error_fields) }).to be true
      end

      it 'rescues filter exception, logs timeout and notifies NewRelic' do
        agent = agent_with_manage_ticket_privilege
        set_run_as_user(agent.email)
        query = '"status:2"'
        timeout_error = SearchService::Errors::RequestTimedOutException.new('ES timed out')
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_raise(timeout_error)
        allow_any_instance_of(::Search::V2::QueryHandler).to receive(:total_entries).and_return(0)
        allow(Rails.logger).to receive(:info).and_call_original
        expect(NewRelic::Agent).to receive(:notice_error).with(timeout_error)
        get(:filter, controller_params(query: query))
        expect(Rails.logger).to have_received(:info).with(a_string_matching(/ServiceBot filter error account:.*user_id/))
        assert_response(204)
      end
    end

    it("create ticket by requester") do
      requester = add_new_user(@account)
      set_run_as_user(requester.email)
      post(:create, construct_params(create_params(:email => requester.email)))
      assert_response(:created)
      match_json(::Ticket::TicketBlueprint.render_as_hash(@account.tickets.find_by(:display_id => assigns(:item).display_id), :view => :service_bot_ticket, :root => :ticket).merge("domain" => @account.host))
    end
    it("create ticket by agent") do
      agent = add_test_agent(@account)
      set_run_as_user(agent.email)
      post(:create, construct_params(create_params(:email => agent.email)))
      match_json(::Ticket::TicketBlueprint.render_as_hash(@account.tickets.find_by(:display_id => assigns(:item).display_id), :view => :service_bot_ticket, :root => :ticket).merge("domain" => @account.host))
      assert_response(:created)
    end
    it("update ticket with invalid id") do
      put(:update, construct_params(:id => 99999999))
      assert_response(404)
    end
    it("ticket update type incident") do
      user = agent_with_edit_ticket_privilege
      update_keys = ["id", "type"]
      ticket = create_ticket(:ticket_type => (TicketConstants::INCIDENT), :responder_id => user.id)
      set_run_as_user(user.email)
      put(:update, construct_params(update_params(ticket.display_id)))
      assert_response(200)
      expect(update_keys).to(eq(JSON.parse(response.body)["ticket"].keys))
    end
    it("ticket update type service request") do
      user = agent_with_edit_ticket_privilege
      ticket = create_ticket(:ticket_type => (TicketConstants::SERVICE_REQUEST), :responder_id => user.id)
      set_run_as_user(user.email)
      put(:update, construct_params(update_params(ticket.display_id)))
      assert_response(200)
    end
    it("update user with no privilege") do
      user = agent_with_no_privilege
      ticket = create_ticket(:ticket_type => (TicketConstants::INCIDENT), :responder_id => user.id)
      set_run_as_user(user.email)
      put(:update, construct_params(update_params(ticket.display_id)))
      assert_response(404)
    end
    it("update requester user scope") do
      user = user_requester_scope
      ticket = create_ticket(:ticket_type => (TicketConstants::INCIDENT), :requester_id => user.id)
      Account.current.features.virtual_agent.create
      set_run_as_user(user.email)
      put(:update, construct_params(update_params(ticket.display_id)))
      Account.current.features.virtual_agent.destroy
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("ticket show") do
      index_keys = ["domain", "helpdesk_agent", "ticket"]
      user = agent_with_manage_ticket_privilege
      set_run_as_user(user.email)
      ticket = create_ticket(:ticket_type => (TicketConstants::INCIDENT), :requester_id => user.id)
      get(:show, controller_params(:id => ticket.display_id))
      assert_response(200)
      expect(index_keys).to(eq(JSON.parse(response.body).keys))
      expect(ticket.display_id).to(eq(JSON.parse(response.body)["ticket"]["id"]))
      expect(true).to(eq(JSON.parse(response.body)["helpdesk_agent"]))
    end
    it("ticket show user with no privilege") do
      user = agent_with_no_privilege
      set_run_as_user(user.email)
      ticket = create_ticket(:ticket_type => (TicketConstants::INCIDENT), :requester_id => user.id)
      get(:show, controller_params(:id => ticket.display_id))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it("ticket show requester user scope") do
      index_keys = ["domain", "helpdesk_agent", "ticket"]
      user = user_requester_scope
      Account.current.features.virtual_agent.create
      set_run_as_user(user.email)
      ticket = create_ticket(:ticket_type => (TicketConstants::INCIDENT), :requester_id => user.id)
      get(:show, controller_params(:id => ticket.display_id))
      Account.current.features.virtual_agent.destroy
      assert_response(200)
      expect(index_keys).to(eq(JSON.parse(response.body).keys))
      expect(ticket.display_id).to(eq(JSON.parse(response.body)["ticket"]["id"]))
      expect(false).to(eq(JSON.parse(response.body)["helpdesk_agent"]))
    end
    it("ticket show invalid id") do
      get(:show, controller_params(:id => -1))
      assert_response(404)
    end
    it("ticket create with custom number datatype as string") do
      begin
        (custom_num_field = create_custom_field(Faker::Lorem.word, "number")
        params = create_params(:email => @agent.email)
        params.merge!(:custom_fields => ({ :"#{custom_num_field.field_display_name}" => "1234567890" }))
        @account.business_rules.destroy_all
        post(:create, construct_params(params))
        assert_response(400)
        response_data = parse_response(response.body)["errors"]
        error_hash = response_data.detect do |h|
          (h["field"] == custom_num_field.field_display_name)
        end
        expect(error_hash["message"]).to(eq("The value provided is of type String.It should be of type Integer")))
      ensure
        custom_num_field.destroy
      end
    end
    it("ticket update with custom number datatype as string") do
      begin
        (custom_num_field = create_custom_field(Faker::Lorem.word, "number")
        tkt = @account.tickets.last
        @account.business_rules.destroy_all
        set_run_as_user(agent_with_edit_ticket_privilege.email)
        put(:update, construct_params(:id => tkt.display_id, :custom_fields => ({ :"#{custom_num_field.field_display_name}" => "1234567890" })))
        assert_response(400)
        response_data = parse_response(response.body)["errors"]
        error_hash = response_data.detect do |h|
          (h["field"] == custom_num_field.field_display_name)
        end
        expect(error_hash["message"]).to(eq("The value provided is of type String.It should be of type Integer")))
      ensure
        custom_num_field.destroy
      end
    end
    it("ticket create with custom number") do
      begin
        (custom_num_field = create_custom_field(Faker::Lorem.word, "number")
        params = create_params(:email => @agent.email)
        params.merge!(:custom_fields => ({ :"#{custom_num_field.field_display_name}" => 1234567890 }))
        post(:create, construct_params(params))
        assert_response(201)
        response_data = parse_response(response.body)["ticket"]
        tkt = @account.tickets.find_by(:display_id => response_data["id"])
        expect(tkt.reload.custom_field[custom_num_field.name]).to(eq(1234567890))
        expect(false).to(eq(response_data.key?("custom_fields"))))
      ensure
        custom_num_field.destroy
      end
    end
    it("ticket update with custom number") do
      custom_num_field = create_custom_field(Faker::Lorem.word, 'number')
      tkt = @account.tickets.last
      set_run_as_user(agent_with_edit_ticket_privilege.email)
      put(:update, construct_params(id: tkt.display_id, description: 'Ticket description', custom_fields: {custom_num_field.field_display_name => 1234567890}))
      assert_response(200)
      response_data = parse_response(response.body)['ticket']
      expect(false).to(eq(response_data.key?('custom_fields')))
      expect(tkt.reload.custom_field[custom_num_field.name]).to(eq(1234567890))
    ensure
      custom_num_field.destroy
    end
    it("ticket create with custom dropdown") do
      begin
        (cust_dd = create_custom_field_dropdown("test_custom_dropdown")
        params = create_params(:email => @agent.email)
        params.merge!(:custom_fields => ({ :"#{cust_dd.field_display_name}" => "Pursuit of Happiness" }))
        post(:create, construct_params(params))
        assert_response(201)
        response_data = parse_response(response.body)["ticket"]
        tkt = @account.tickets.find_by(:display_id => response_data["id"])
        expect(tkt.reload.custom_field[cust_dd.name]).to(eq("Pursuit of Happiness"))
        expect(false).to(eq(response_data.key?("custom_fields"))))
      ensure
        cust_dd.destroy
      end
    end
  end
end
