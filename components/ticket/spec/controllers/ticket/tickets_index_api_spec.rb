
require("sidekiq/testing")
require_relative '../../spec_helper'
module Ticket
  RSpec.describe TicketsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::TicketsTestHelper)
    include(::Ticket::TicketsPublicApiHelper)
    include(::Ticket::TicketsPrivateApiHelper)
    include(::FulfillServiceRequestTestHelper)
    include(::Ticket::TicketFieldsTestHelper)
    include WorkspaceHelper
    include RolesHelper
    include NoteHelper
    include ::WorkspaceHelper
    include Itil::BoLegoHelper
    include ClientHelper

    before do
      setup
      Sidekiq::Worker.clear_all
      common_setup
    end
    @@before_all_run = false
    def common_setup
      @account.reload
      return if @@before_all_run
      @@before_all_run = true
      login_as_ticket_agent
    end
    def wrap_cname(params = {})
      { :ticket => params }
    end

    class Response
      attr_accessor :code, :body, :status

      def initialize(code = 200, body = {}, status = 200)
        @code = code
        @body = body
        @status = status
      end
    end

    it("index public api with invalid params") do
      index_params = build_index_params(:filter => "x")
      get(:index, controller_params(index_params, true))
      pattern = [bad_request_error_pattern('filter', :not_included, list: 'new_and_my_open,watching,spam,deleted,archived')]
      assert_response(400)
      match_json(pattern)
    end
    it("index public api with invalid params value") do
      index_params = build_index_params(:order_by => 12)
      get(:index, controller_params(index_params, true))
      pattern = [bad_request_error_pattern('order_by', :not_included, list: 'subject,requester_name,due_by,status,priority,department_name,source_name,impact,urgency,category,sub_category,item_category,requester_location_name,created_at,updated_at,closed_date,requester_vip,resolved_date,created_by_user_name,ticket_category,xla_score,ffs_01,planned_start_date,planned_end_date')]
      assert_response(400)
      match_json(pattern)
    end
    it("mobile index private api with requester filter") do
      begin
        primary_ws = Workspace.primary_workspace
        test_role = Role.find_by(name: 'IT Agent')
        ws_info = {
          workspace_info: [
            { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        tkt1 = create_ticket(requester_id: agent.id)
        tkt2 = create_ticket(requester_id: agent.id)
        index_params = build_private_index_params({requester_id: agent.id, fallback: 'db'})
        @request.user_agent = "#{AppConfig[:app_name]}_Native_Android"
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(User.find_by(id: agent.id).mobile_auth_token, 'X')
        get(:index, controller_params(index_params, false))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['tickets'].first['requester_id']).to(eq(agent.id))
        expect(response['tickets'].length).to(eq(2))
      ensure
        (tkt1.destroy
        tkt2.destroy
        stub_public_api)
      end
    end
    it("index public api with new and my open") do
      index_params = build_index_params(:filter => "new_and_my_open")
      Helpdesk::Ticket.update_all(:status => 3)
      Helpdesk::Ticket.first.update(:status => 2, :responder_id => @agent.id, :deleted => false, :spam => false)
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_count = @account.tickets.where("status=2 AND responder_id=? AND deleted=false AND spam=false", @agent.id).count
      expect(response["tickets"].size).to(eq(tkt_count))
    end
    it("index public api with default filter") do
      get(:index, controller_params(build_index_params))
      assert_response(200)
    end

    it 'should add a note in ticket and verify that ticket is enqueued for updated_at changes' do
      test_ticket_for_note = create_ticket
      test_ticket_for_note.status = 3
      test_ticket_for_note.save!
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        queue_name = LoadBalancedSidekiqWorker.balanced_queue_name(:es_v2)
        job = Sidekiq::Queues.jobs_by_queue[queue_name]
        expect(job.count == 0).to be_eql(true)
        create_note({source: 1,
          status: 2,
          ticket_id: test_ticket_for_note.id,
          body: Faker::Lorem.paragraph,
          private: true,
          user_id: @agent.id})
        job = Sidekiq::Queues.jobs_by_queue[queue_name]
        expect(job.count > 1).to be_eql(true) # note + ticket (search+central)
      end
    end

    it("index public api with ticket type service request") do
      Helpdesk::Ticket.first.update(:ticket_type => "Service Request")
      index_params = build_index_params(:type => "Service Request")
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].size).to(eq(@account.service_requests.size))
    end
    it("index public api with spam") do
      index_params = build_index_params(:filter => "spam")
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].size).to(eq(@account.tickets.where(:spam => true).count))
    end
    it("index public api with deleted") do
      t = create_ticket
      t.update_column(:deleted, true)
      index_params = build_index_params(:filter => "deleted")
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].detect { |tkt| tkt["id"].eql?(t.display_id) }["deleted"]).to(be_truthy)
    end
    it("index public api with requester filter") do
      user_id = User.first.id
      Helpdesk::Ticket.update_all(:requester_id => user_id)
      index_params = build_index_params(:requester_id => user_id)
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].first["requester_id"]).to(eq(user_id))
    end
    it("index public api with filter and requester email") do
      user = add_new_user(@account)
      tkt = @account.tickets.first
      tkt.update(:requester_id => user.id)
      index_params = build_index_params(:email => user.email)
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].first["requester_id"]).to(eq(user.id))
    end
    it("index public api with filter and requester") do
      user = add_new_user(@account)
      @account.tickets.first.update(:requester_id => user.id, :status => 4)
      index_params = build_index_params(:filter => "new_and_my_open", :requester_id => user.id)
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].size).to(eq(0))
      Helpdesk::Ticket.where(:deleted => 0, :spam => 0).first.update(:requester_id => user.id, :status => 2)
      index_params = build_index_params(:filter => "new_and_my_open", :requester_id => user.id)
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].size).to(eq(1))
    end
    it("index public api with include requester") do
      index_params = build_index_params(:include => "requester")
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.where(:display_id => tkt_json["id"]).first
      pattern = ticket_pattern(tkt, include: 'requester', workspace_id: Workspace.primary_workspace_display_id)
      expect(tkt_json).to match_json_expression(pattern)
    end
    it("index public api with include tags") do
      index_params = build_index_params(:include => "tags")
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.where(:display_id => tkt_json["id"]).first
      pattern = ticket_pattern(tkt, include: 'tags', workspace_id: Workspace.primary_workspace_display_id)
      expect(tkt_json).to match_json_expression(pattern)
    end
    it("index public api with include stats") do
      index_params = build_index_params(:include => "stats")
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.where(:display_id => tkt_json["id"]).first
      pattern = ticket_pattern(tkt, include: 'stats', workspace_id: Workspace.primary_workspace_display_id)
      expect(tkt_json).to match_json_expression(pattern)
    end
    it("index public api with invalid include value") do
      index_params = build_index_params(:include => "test")
      get(:index, controller_params(index_params, true))
      assert_response(400)
      match_json([bad_request_error_pattern('include', :not_included, {list: 'requester, stats, tags, requested_for, department, created_by, onboarding_context, offboarding_context, skill', code: :invalid_value})])
    end
    it("index public api with wrong type include") do
      index_params = build_index_params(:include => (["test"]))
      get(:index, controller_params(index_params, true))
      assert_response(400)
      match_json([bad_request_error_pattern("include", :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "String", :given_data_type => "Array", :prepend_msg => :input_received)])
    end
    it("index with invalid params") do
      index_params = build_private_index_params(:filter => "x")
      get(:index, controller_params(index_params, true))
      pattern = [bad_request_error_pattern("filter", :invalid_filter)]
      assert_response(400)
      match_json(pattern)
    end
    it("index with invalid params value") do
      index_params = build_private_index_params(:order_by => 12)
      get(:index, controller_params(index_params, true))
      pattern = [bad_request_error_pattern('order_by', :not_included, list: 'subject,requester_name,due_by,status,priority,department_name,source_name,impact,urgency,category,sub_category,item_category,requester_location_name,created_at,updated_at,closed_date,requester_vip,resolved_date,created_by_user_name,ticket_category,xla_score,ffs_01,planned_start_date,planned_end_date')]
      assert_response(400)
      match_json(pattern)
    end
    it("index with monitored by") do
      index_params = build_private_index_params({filter: 'monitored_by', fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].size).to(eq(0))
      subscription = FactoryBot.build(:subscription, account_id: @account.id, ticket_id: Helpdesk::Ticket.first.id, user_id: @agent.id)
      subscription.save
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].size).to(eq(1))
    end
    it("index with new and my open") do
      index_params = build_private_index_params({filter: 'new_and_my_open', fallback: 'db'})
      Helpdesk::Ticket.update_all(:status => 3)
      Helpdesk::Ticket.first.update(:status => 2, :responder_id => @agent.id, :deleted => false, :spam => false)
      get(:index, controller_params(index_params, true))
      assert_response(200)
    end

    it("index with my open and pending tickets custom filter") do
      my_open_and_pending_filter = @account.ticket_filters.find_by(:name => "My Open and Pending Tickets", :model_class_name => "Helpdesk::Ticket")
      index_params = build_private_index_params(:filter => my_open_and_pending_filter.id)
      Helpdesk::Ticket.update_all(:status => 2)
      ticket_ids = Helpdesk::Ticket.all.ids
      result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      get(:index, controller_params(index_params, true))
      assert_response(200)
    end

    it("index with default filter") do
      get(:index, controller_params(build_private_index_params({fallback: 'db'})))
      assert_response(200)
    end

    it("index with ticket type") do
      create_ticket
      Helpdesk::Ticket.last.update(:ticket_type => "Service Request")
      index_params = build_private_index_params({fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['tickets'].select { |ticket| ticket['type'] == 'Service Request' }.size).to(eq(@account.service_requests.limit(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]).size))
    end

    it("index with default filter order by") do
      Helpdesk::Ticket.update_all(:created_at => 2.months.ago)
      ticket_ids = []
      Helpdesk::Ticket.first(2).each do |x|
        x.update(:created_at => 1.months.ago, :deleted => false, :spam => false)
        (ticket_ids << x.id)
      end
      result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      index_params = build_private_index_params(:order_by => "status")
      get(:index, controller_params(index_params, true))
      assert_response(200)
    end

    it("index with spam") do
      index_params = build_private_index_params({filter: 'spam', fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].size).to(eq(@account.tickets.where(:spam => true).count))
    end

    it("index with deleted") do
      t = create_ticket
      t.update_column(:deleted, true)
      index_params = build_private_index_params({filter: 'deleted', fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
    end

    it("index with requester filter") do
      user_id = User.first.id
      Helpdesk::Ticket.update_all(:requester_id => user_id)
      index_params = build_private_index_params({requester_id: user_id, fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].first["requester_id"]).to(eq(user_id))
    end

    it("index with filter and requester email") do
      user = add_new_user(@account)
      tkt = @account.tickets.first
      tkt.update(:requester_id => user.id)
      index_params = build_private_index_params({email: user.email, fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].first["requester_id"]).to(eq(user.id))
    end

    it("index with filter and requester") do
      user = add_new_user(@account)
      @account.tickets.first.update(:requester_id => user.id, :status => 4)
      index_params = build_private_index_params({filter: 'new_and_my_open', requester_id: user.id, fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].size).to(eq(0))
      Helpdesk::Ticket.where(:deleted => 0, :spam => 0).first.update(:requester_id => user.id, :status => 2)
      index_params = build_private_index_params({filter: 'new_and_my_open', requester_id: user.id, fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response["tickets"].size).to(eq(1))
    end

    it("index with include requester") do
      index_params = build_private_index_params({include: 'requester', fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.where(:display_id => tkt_json["id"]).first
      pattern = private_index_ticket_pattern(tkt, :include => "requester")
      expect(tkt_json).to match_json_expression(pattern)
    end

    it("index with include requester with location") do
      begin
        user = add_new_user(@account)
        ticket = create_ticket(:requester_id => user.id)
        user.location_id = Cmdb::Location.first.id
        user.save!
        index_params = build_private_index_params({include: 'requester', order_type: 'desc', fallback: 'db'})
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        tkt_json = response["tickets"].find { |h| (h["display_id"] == ticket.display_id) }
        tkt = @account.tickets.where(:display_id => ticket.display_id).first
        pattern = private_index_ticket_pattern(tkt, :include => "requester")
        expect(tkt_json).to match_json_expression(pattern)
      ensure
        ticket.destroy
        user.destroy
      end
    end

    context 'skill name add in public api' do
      before do
        allow_any_instance_of(Account).to receive(:agent_skills_configured?).and_return(true)
      end

      it 'index public api with include skill name' do
        get(:index, controller_params(include: 'skill'))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response['tickets'].first.key?('skill')).to be(true)
      end

      it 'index public api with include skill name' do
        allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
        get(:index, controller_params(include: 'skill', filter: 'archived'))
        assert_response(200)
      end

      it 'should return early from preload_skills_data when @items is empty' do
        controller_instance = controller
        controller_instance.instance_variable_set(:@items, [])
        result = controller_instance.send(:preload_skills_data)
        expect(result).to be_nil
      end

      it 'should return empty hash from preload_skills_data when skill_ids is empty' do
        ticket1 = double('ticket1', skill_id: nil)
        ticket2 = double('ticket2', skill_id: nil)
        controller_instance = controller
        controller_instance.instance_variable_set(:@items, [ticket1, ticket2])
        result = controller_instance.send(:preload_skills_data)
        expect(result).to eq({})
      end
    end

    describe 'for status page incident filters' do
      before(:each) do
        @account.features.status_page.create
      end

      it 'ticket index should list all tickets if invalid operator is sent' do
        begin
          ticket_with_sp = create_ticket(status_page_ref_id: Faker::Number.number(digits: 8))
          ticket_without_sp = create_ticket
          index_params = build_private_index_params({query_hash: [{ condition: 'status_page_incident_id', operator: 'invalid_operator', type: 'default', value: nil }].to_json, order_type: 'desc', fallback: 'db'})
          get :index, params: controller_params(index_params, true)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response = parse_response(@response.body)
          tkt_json = response['tickets'].find { |h| (h['display_id'] == ticket_with_sp.display_id) }
          tkt_without_sp_json = response['tickets'].find { |h| (h['display_id'] == ticket_without_sp.display_id) }
          expect(tkt_json['status_page_ref_id']).to be_eql(ticket_with_sp.status_page_ref_id)
          expect(tkt_without_sp_json['status_page_ref_id']).to(be_nil)
        ensure
          ticket_with_sp.destroy
          ticket_without_sp.destroy
        end
      end

      it 'ticket index should throw error when invalid query hash is sent' do
        index_params = build_private_index_params(query_hash: [{ operator: nil, type: 'default', value: nil }], order_type: 'desc')
        get :index, params: controller_params(index_params, true)[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'ticket index with status page incidents published' do
        begin
          ticket_with_sp = create_ticket(status_page_ref_id: Faker::Number.number(digits: 8))
          index_params = build_private_index_params({query_hash: [{ condition: 'status_page_incident_id', operator: 'is_provided', type: 'default', value: 'is_provided' }].to_json, order_type: 'desc', fallback: 'db'})
          get :index, params: controller_params(index_params, true)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response = parse_response(@response.body)
          tkt_json = response['tickets'].find { |h| (h['display_id'] == ticket_with_sp.display_id) }
          expect(tkt_json['status_page_ref_id']).to be_eql(ticket_with_sp.status_page_ref_id)
        ensure
          ticket_with_sp.destroy
        end
      end

      it 'ticket index with status page incidents not published' do
        begin
          ticket_with_sp = create_ticket(status_page_ref_id: Faker::Number.number(digits: 8))
          ticket_without_sp = create_ticket
          index_params = build_private_index_params({query_hash: [{ condition: 'status_page_incident_id', operator: 'is_not_provided', type: 'default', value: 'is_not_provided' }].to_json, order_type: 'desc', fallback: 'db'})
          get :index, params: controller_params(index_params, true)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response = parse_response(@response.body)
          tkt_json = response['tickets'].find { |h| (h['display_id'] == ticket_with_sp.display_id) }
          tkt_without_sp_json = response['tickets'].find { |h| (h['display_id'] == ticket_without_sp.display_id) }
          expect(tkt_json).to(be_nil)
          expect(tkt_without_sp_json['status_page_ref_id']).to(be_nil)
        ensure
          ticket_with_sp.destroy
          ticket_without_sp.destroy
        end
      end

      it 'advanced filters - ticket index with status page incidents published' do
        begin
          ticket_ids = []
          3.times do
            ticket_with_sp = create_ticket(status_page_ref_id: Faker::Number.number(digits: 8))
            ticket_ids << ticket_with_sp.id
          end
          Account.current.enable_created_by_field! # For sideloading schemaless tickets
          allow_any_instance_of(Account).to(receive(:workload_management_enabled?).and_return(true)) # For sideloading schema_less_ticket
          result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids }.to_json
          req_client = Response.new('')
          req_client.status = 200
          req_client.body = result_hash
          allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
          advanced_query_hash = {
            all: [{ condition: 'responder_id', operator: 'is_in', type: 'default', value: ([@agent.id.to_s]) },
                  { condition: 'status_page_incident_id', operator: 'is_provided', type: 'default', value: 'is_provided' }],
            any: [{ condition: 'status', operator: 'is_in', tye: 'default', value: [2, 3] }]
          }.to_json
          index_params = build_private_index_params(advanced_query_hash: advanced_query_hash)
          get :index, params: controller_params(index_params, true)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response = parse_response(@response.body)
          expect(0).to(eq(response['meta']['offset']))
          expect(false).to(eq(response['meta']['has_next']))
          expect(3).to(eq(response['meta']['count']))
        end
      end
    end

    describe 'client/workspace multi select filter' do
      let(:workspaces) { Array.new(3) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) } }
      let(:ticket_ids) do
        workspaces.map { |workspace| create_ticket(workspace_id: workspace.display_id).id }
      end
      let(:result_hash) { { 'total' => ticket_ids.count, 'results' => ticket_ids }.to_json }
      let(:workspace_filter_value) { workspaces.map { |ws| { id: ws.display_id.to_s } } }
      let(:status_filter) { { condition: 'status', operator: 'is_in', type: 'default', value: [2, 3] } }

      before do
        Account.current.enable_msp_ws_multi_select!
        Account.current.enable_created_by_field! # For sideloading schemaless tickets
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
        req_client = Response.new('')
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchClient::Client).to receive(:get_listview).and_return(SearchClient::Response.new(req_client))
      end

      after do
        Account.current.clear_msp_ws_multi_select!
      end

      shared_examples 'workspace multi select filter' do
        it 'basic filters - ticket index with multiple workspace ids', testID: %w(61764602) do
          query_hash = [{
            condition: 'workspace_id',
            operator: 'is_in',
            type: 'default',
            value: workspace_filter_value
          }, status_filter].to_json
          index_params = build_private_index_params(query_hash: query_hash)
          get :index, params: controller_params(index_params, true)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['meta']).to be_present
          expect(parsed_response['meta']).to match(hash_including('offset' => 0, 'has_next' => false, 'count' => 3))
        end

        it 'advanced filters - ticket index with multiple workspace ids', testID: %w(61764604) do
          advanced_query_hash = {
            all: [{
              condition: 'workspace_id',
              operator: 'is_in',
              type: 'default',
              value: workspace_filter_value
            }],
            any: [status_filter]
          }.to_json
          index_params = build_private_index_params(advanced_query_hash: advanced_query_hash)
          get :index, params: controller_params(index_params, true)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['meta']).to be_present
          expect(parsed_response['meta']).to match(hash_including('offset' => 0, 'has_next' => false, 'count' => 3))
        end
      end

      context 'when account is in MSP', account_mode: :msp do
        include_examples 'workspace multi select filter'

        context 'when tickets i requested for filter is accessed' do
          let!(:ticket) { create_ticket(requester_id: @agent.id) }
          let(:result_hash) { { 'total' => ticket_ids.count, 'results' => [ticket.id]}.to_json }

          before do
            req_client = Response.new('')
            req_client.status = 200
            req_client.body = result_hash
            allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
          end

          it 'should list the tickets raised by me' do
            index_params = build_private_index_params({filter: 'requested_by_me'})
            get :index, controller_params(index_params, true)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['tickets'].first['display_id']).to eq(ticket.display_id)
          end
        end

        context 'when tickets list page is accessed with unsaved view' do
          let!(:ticket) { create_ticket }
          let(:result_hash) { { 'total' => ticket_ids.count, 'results' => [ticket.id]}.to_json }

          before do
            req_client = Response.new('')
            req_client.status = 200
            req_client.body = result_hash
            allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
          end

          shared_examples 'workspace_id filter variations' do |operator, value_type, value|
            context "when operator is #{operator} and value is of type #{value_type}" do
              let(:query_hash) do
                [{
                  condition: 'workspace_id',
                  operator: operator,
                  type: 'default',
                  value: value
                }, status_filter].to_json
              end

              it 'should list the tickets without errors' do
                index_params = build_private_index_params(query_hash: query_hash)
                get :index, params: controller_params(index_params, true)[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['tickets'].first['display_id']).to eq(ticket.display_id)
              end
            end
          end

          include_examples 'workspace_id filter variations', 'is', 'string', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
          include_examples 'workspace_id filter variations', 'is', 'integers', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_i
          include_examples 'workspace_id filter variations', 'is', 'array of integers', [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_i]
          include_examples 'workspace_id filter variations', 'is', 'array of strings', [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s]
          include_examples 'workspace_id filter variations', 'is', 'array of hash', [{ id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s }]
          include_examples 'workspace_id filter variations', 'is', 'array of action controller parameters', [ActionController::Parameters.new(id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)]
          include_examples 'workspace_id filter variations', 'is_in', 'string', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
          include_examples 'workspace_id filter variations', 'is_in', 'integers', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_i
          include_examples 'workspace_id filter variations', 'is_in', 'array of integers', [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_i]
          include_examples 'workspace_id filter variations', 'is_in', 'array of strings', [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s]
          include_examples 'workspace_id filter variations', 'is_in', 'array of hash', [{ id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s }]
          include_examples 'workspace_id filter variations', 'is_in', 'array of action controller parameters', [ActionController::Parameters.new(id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)]
        end
      end

      context 'when account is in ITSM' do
        include_examples 'workspace multi select filter'
      end

      describe 'client ACL when account is in MSP mode', account_mode: :msp do
        context 'and msp_client_acl flag is enabled' do
          let(:client1) { create_client }
          let(:client2) { create_client }
          let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])  }

          before do
            allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
          end

          context 'when agent has entire helpdesk access' do
            let!(:agent) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], workspace_id: client1.display_id }] }) }
            let!(:ticket1) { create_ticket(workspace_id: client1.display_id) }
            let!(:ticket2) { create_ticket(workspace_id: client2.display_id) }

            before do
              allow(controller).to receive(:current_user).and_return(agent)
            end

            it 'should list tickets only from workspaces assigned to the agent', testID: %w(61777222 61777271) do
              index_params = build_private_index_params({ fallback: 'db' })
              get :index, params: controller_params(index_params, true)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['tickets'].size).to be_eql(1)
            end
          end

          context 'when agent has member groups access' do
            let(:ws_info) do
              {
                workspace_info: [
                  { workspace_id: client1.display_id, observer_of: [], member_of: [group1.id], roles: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']  }] }
                ]
              }
            end
            let!(:agent) { add_test_agent(@account, ws_info) }
            let(:group1) { create_group(@account, {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }
            let(:group2) { create_group(@account, {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }
            let!(:ticket1) { create_ticket({workspace_id: client1.display_id}, group1) }
            let!(:ticket2) { create_ticket({workspace_id: client1.display_id}, group2) }

            before do
              allow(controller).to receive(:current_user).and_return(agent)
            end

            it 'should list tickets if agent is part of the group', testID: %w(61777222 61777271) do
              index_params = build_private_index_params({ fallback: 'db' })
              get :index, params: controller_params(index_params, true)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['tickets'].size).to be_eql(1)
            end
          end

          context 'when agent has specified groups access' do
            let(:ws_info) do
              {
                workspace_info: [
                  { workspace_id: client1.display_id, observer_of: [], member_of: [group1.id], roles: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group1.id }] }
                ]
              }
            end
            let!(:agent) { add_test_agent(@account, ws_info) }
            let(:group1) { create_group(@account, {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }
            let(:group2) { create_group(@account, {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }
            let!(:ticket1) { create_ticket({workspace_id: client1.display_id}, group1) }
            let!(:ticket2) { create_ticket({workspace_id: client1.display_id}, group2) }

            before do
              allow(controller).to receive(:current_user).and_return(agent)
            end

            it 'should list tickets if agent is part of the group', testID: %w(61777222 61777271) do
              index_params = build_private_index_params({ fallback: 'db' })
              get :index, params: controller_params(index_params, true)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['tickets'].size).to be_eql(1)
            end
          end

          context 'when agent has assigned items access' do
            let(:ws_info) do
              {
                workspace_info: [
                  { workspace_id: client1.display_id, observer_of: [], member_of: [], roles: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
                ]
              }
            end
            let!(:agent1) { add_test_agent(@account, ws_info) }
            let!(:agent2) { add_test_agent(@account, ws_info) }
            let!(:ticket1) { create_ticket({workspace_id: client1.display_id, responder_id: agent1.id}) }
            let!(:ticket2) { create_ticket({workspace_id: client1.display_id, responder_id: agent2.id}) }

            before do
              allow(controller).to receive(:current_user).and_return(agent1)
            end

            it 'should list tickets if agent is part of the group', testID: %w(61777222 61777271) do
              index_params = build_private_index_params({ fallback: 'db' })
              get :index, params: controller_params(index_params, true)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['tickets'].size).to be_eql(1)
            end
          end
        end
      end
    end

    describe 'for post incident report filters' do
      before(:each) do
        @account.clear_account_features_cache
        unless @account.features.major_incident?
          Sidekiq::Testing.inline! do
            allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
            @account.features.major_incident.create
          end
        end
        Current::MajorIncident.mim_event!
        allow(CloudAdapter::Storage).to receive(:store)
        allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
        allow(CloudAdapter::Storage).to receive(:delete)
      end

      it 'ticket index should list all tickets if invalid operator is sent' do
        begin
          ticket_with_pir = create_ticket(priority: 3, urgency: 1, status: 4, responder_id: @agent.id, ticket_type: TicketConstants::MAJOR_INCIDENT)
          FactoryBot.create(:post_incident_report, ticket_id: ticket_with_pir.id, updated_by: @agent.id, workspace_id: ticket_with_pir.workspace_id)
          ticket_without_pir = create_ticket(priority: 3, urgency: 1, status: 4, responder_id: @agent.id, ticket_type: TicketConstants::MAJOR_INCIDENT)
          index_params = build_private_index_params({query_hash: [{ condition: 'post_incident_report', operator: 'invalid_operator', type: 'default', value: nil }].to_json, order_type: 'desc', fallback: 'db'})
          get :index, params: controller_params(index_params, true)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response = parse_response(@response.body)
          tkt_json = response['tickets'].find { |h| (h['display_id'] == ticket_with_pir.display_id) }
          tkt_without_pir_json = response['tickets'].find { |h| (h['display_id'] == ticket_without_pir.display_id) }
          expect(tkt_json['display_id']).to be_eql(ticket_with_pir.display_id)
          expect(tkt_without_pir_json['display_id']).to be_eql(ticket_without_pir.display_id)
        ensure
          ticket_with_pir.destroy
          ticket_without_pir.destroy
        end
      end

      it 'ticket index should throw error when invalid query hash is sent' do
        index_params = build_private_index_params(query_hash: [{ operator: nil, type: 'default', value: nil }], order_type: 'desc')
        get :index, params: controller_params(index_params, true)[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'ticket index with post incident report' do
        begin
          ticket_with_pir = create_ticket(priority: 3, urgency: 1, status: 4, responder_id: @agent.id, ticket_type: TicketConstants::MAJOR_INCIDENT)
          FactoryBot.create(:post_incident_report, ticket_id: ticket_with_pir.id, updated_by: @agent.id, workspace_id: ticket_with_pir.workspace_id)
          index_params = build_private_index_params({query_hash: [{ condition: 'post_incident_report', operator: 'is_provided', type: 'default', value: 'is_provided' }].to_json, order_type: 'desc', fallback: 'db'})
          get :index, params: controller_params(index_params, true)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response = parse_response(@response.body)
          tkt_json = response['tickets'].find { |h| (h['display_id'] == ticket_with_pir.display_id) }
          expect(tkt_json['display_id']).to be_eql(ticket_with_pir.display_id)
        ensure
          ticket_with_pir.destroy
        end
      end

      it 'ticket index without post incident report' do
        begin
          ticket_with_pir = create_ticket(priority: 3, urgency: 1, status: 4, responder_id: @agent.id, ticket_type: TicketConstants::MAJOR_INCIDENT)
          FactoryBot.create(:post_incident_report, ticket_id: ticket_with_pir.id, updated_by: @agent.id, workspace_id: ticket_with_pir.workspace_id)
          ticket_without_pir = create_ticket(priority: 3, urgency: 1, status: 4, responder_id: @agent.id, ticket_type: TicketConstants::MAJOR_INCIDENT)
          index_params = build_private_index_params({query_hash: [{ condition: 'post_incident_report', operator: 'is_not_provided', type: 'default', value: 'is_not_provided' }].to_json, order_type: 'desc', fallback: 'db'})
          get :index, params: controller_params(index_params, true)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response = parse_response(@response.body)
          tkt_json = response['tickets'].find { |h| (h['display_id'] == ticket_with_pir.display_id) }
          tkt_without_pir_json = response['tickets'].find { |h| (h['display_id'] == ticket_without_pir.display_id) }
          expect(tkt_json).to(be_nil)
          expect(tkt_without_pir_json).to be_present
        ensure
          ticket_with_pir.destroy
          ticket_without_pir.destroy
        end
      end

      it 'advanced filters - ticket index with post incident report' do
        begin
          ticket_ids = []
          3.times do
            ticket_with_pir = create_ticket(priority: 3, urgency: 1, status: 4, responder_id: @agent.id, ticket_type: TicketConstants::MAJOR_INCIDENT)
            FactoryBot.create(:post_incident_report, ticket_id: ticket_with_pir.id, updated_by: @agent.id, workspace_id: ticket_with_pir.workspace_id)
            ticket_ids << ticket_with_pir.id
          end
          Account.current.enable_created_by_field! # For sideloading schemaless tickets
          allow_any_instance_of(Account).to(receive(:workload_management_enabled?).and_return(true)) # For sideloading schema_less_ticket
          result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids }.to_json
          req_client = Response.new('')
          req_client.status = 200
          req_client.body = result_hash
          allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
          advanced_query_hash = {
            all: [{ condition: 'responder_id', operator: 'is_in', type: 'default', value: ([@agent.id.to_s]) },
                  { condition: 'post_incident_report', operator: 'is_provided', type: 'default', value: 'is_provided' }],
            any: [{ condition: 'status', operator: 'is_in', tye: 'default', value: [2, 3] }]
          }.to_json
          index_params = build_private_index_params(advanced_query_hash: advanced_query_hash)
          get :index, params: controller_params(index_params, true)[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          response = parse_response(@response.body)
          expect(0).to(eq(response['meta']['offset']))
          expect(false).to(eq(response['meta']['has_next']))
          expect(3).to(eq(response['meta']['count']))
        end
      end
    end

    it("index in freshid v2 with include requester") do
      user = add_new_user(@account)
      user.freshid_user_id = 1234567890
      user.save!
      tkt = @account.tickets.first
      tkt.update(:requester_id => user.id)
      allow_any_instance_of(User).to(receive(:freshid_org_v2_enabled_account?).and_return(true))
      index_params = build_private_index_params({include: 'requester', fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.where(:display_id => tkt_json["id"]).first
      pattern = private_index_ticket_pattern(tkt, :include => "requester")
      expect(tkt_json).to match_json_expression(pattern)
    end

    it("index with include tags") do
      index_params = build_private_index_params({include: 'tags', fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.where(:display_id => tkt_json["id"]).first
      pattern = private_index_ticket_pattern(tkt, :include => "tags")
      expect(tkt_json).to match_json_expression(pattern)
    end

    it("index with tags filter from search ember enabled") do
      begin
        @account.tags.destroy_all
        tag = FactoryBot.create(:tag, name: 'testembertag1')
        ticket_ids = []
        3.times do
          ticket = create_ticket
          tag_uses = FactoryBot.create(:tag_uses, tag_id: tag.id, taggable_type: 'Helpdesk::Ticket', taggable_id: ticket.id)
          (ticket_ids << { "id" => ticket.id })
        end
        result_hash = { "total" => 3, "results" => ticket_ids }.to_json
        req_client = Response.new("")
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchService::Client).to(receive(:query).and_return(SearchService::Response.new(req_client)))
        index_params = build_private_index_params({include: 'tags', query_hash: [{ condition: 'tags', operator: 'is_in', type: 'default', value: (['testembertag1']) }].to_json, fallback: 'db'})
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response["tickets"].size).to(eq(3))
        expect(0).to(eq(response["meta"]["offset"]))
        expect(false).to(eq(response['meta']['has_next']))
      ensure
        @account.tags.destroy_all
      end
    end

    it('index with tags filter from search ember enabled and mismtach in tickets') do
      begin
        @account.tags.destroy_all
        tag = FactoryBot.create(:tag, name: 'testembertag1')
        ticket_ids = []
        3.times do
          ticket = create_ticket
          FactoryBot.create(:tag_uses, tag_id: tag.id, taggable_type: 'Helpdesk::Ticket', taggable_id: ticket.id)
          (ticket_ids << { 'id' => ticket.id })
        end
        ticket_ids << { 'id' => (Account.current.tickets.last.id + 56447) } # random not present in account
        result_hash = { 'total' => 4, 'results' => ticket_ids }.to_json
        req_client = Response.new('')
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchService::Client).to(receive(:query).and_return(SearchService::Response.new(req_client)))
        index_params = build_private_index_params({include: 'tags', query_hash: [{ condition: 'tags', operator: 'is_in', type: 'default', value: (['testembertag1']) }].to_json, fallback: 'db'})
        get(:index, controller_params(index_params, true))
        assert_response(200)
      ensure
        @account.tags.destroy_all
      end
    end

    it("index with tags filter empty results from search ember enabled") do
      begin
        result_hash = { "total" => 0, "results" => ([]) }.to_json
        req_client = Response.new("")
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchService::Client).to(receive(:query).and_return(SearchService::Response.new(req_client)))
        index_params = build_private_index_params({include: 'tags', query_hash: [{ condition: 'tags', operator: 'is_in', type: 'default', value: (['testembertag2']) }].to_json, fallback: 'db'})
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(0).to(eq(response["meta"]["offset"]))
        expect(false).to(eq(response['meta']['has_next']))
      end
    end

    it('index with ticket_filters feature enabled') do
      ticket_ids = []
      3.times do
        ticket = create_ticket
        (ticket_ids << ticket.id)
      end
      result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      # To test not preloading schemalessticket
      allow_any_instance_of(Account).to(receive(:workload_management_enabled?).and_return(false))
      Account.current.features.status_page.destroy
      stub_private_api
      get(:index, controller_params({ page: 1 }, true))
      assert_response(200)
    end

    it('index with ticket_filters enabled and invalid order_by') do
      stub_private_api
      get(:index, controller_params({ page: 1, order_by: 'impact_name' }, true))
      assert_response(400)
      get(:index, controller_params({ page: 1, order_by: 'urgency_name' }, true))
      assert_response(400)
      get(:index, controller_params({ page: 1, order_by: 'priority_name' }, true))
      assert_response(400)
    end

    it('index with ticket_filters feature enabled and mismatch in tickets') do
      ticket_ids = []
      3.times do
        ticket = create_ticket
        (ticket_ids << ticket.id)
      end
      ticket_ids << (Account.current.tickets.last.id + 65476) # random id not present in account
      result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      stub_private_api
      get(:index, controller_params({ page: 1 }, true))
      assert_response(200)
    end

    it('when ticket_filters and default filter deleted should return the deleted ticket') do
      begin
        ticket_ids = []
        3.times do
          ticket = create_ticket
          (ticket_ids << ticket.id)
        end
        result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
        req_client = Response.new('')
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
        index_params = build_private_index_params({filter: 'deleted'})
        get(:index, controller_params(index_params, true))
        assert_response(200)
      end
    end
    it('index should always hit search list api when ticket_filters is enabled') do
      begin
        result_hash = { 'total' => 0, 'results' => ([]) }.to_json
        req_client = Response.new('')
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
        index_params = build_private_index_params
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(0).to(eq(response['meta']['offset']))
        expect(false).to(eq(response['meta']['has_next']))
        expect(0).to(eq(response['meta']['count']))
      end
    end

    it('index should return ticket 9900 to 10000 when ticket_filters is enabled and page 334 per_page 30 is sent') do
      begin
        result_hash = { 'total' => 0, 'results' => ([]) }.to_json
        req_client = Response.new('')
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
        index_params = build_private_index_params(page: 334)
        index_params[:per_page] = 30
        get(:index, controller_params(index_params, true))
        assert_response(200)
      end
    end

    it('index should always hit search list api when ticket_filters is enabled for spam filter') do
      begin
        result_hash = { 'total' => 0, 'results' => ([]) }.to_json
        req_client = Response.new('')
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
        index_params = build_private_index_params(filter: 'spam')
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(0).to(eq(response['meta']['offset']))
        expect(false).to(eq(response['meta']['has_next']))
        expect(0).to(eq(response['meta']['count']))
      end
    end

    it('when ticket_filters is enabled count of the tickets should come in meta') do
      begin
        ticket_ids = []
        3.times do
          ticket = create_ticket
          (ticket_ids << ticket.id)
        end
        result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
        req_client = Response.new('')
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
        index_params = build_private_index_params
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(ticket_ids.count).to(eq(response['meta']['count']))
      end
    end

    it('when ticket_filters is enabled and search service responds with error, and instead should respond with 206 and fallback to db') do
      begin
        req_client = Response.new('')
        req_client.status = 500
        req_client.body = SearchService::Errors::RequestTimedOutException
        allow_any_instance_of(Ticket::TicketsController).to(receive(:ember_source?).and_return(true))
        allow_any_instance_of(Filter::TicketEsFilter).to(receive(:initialize).and_raise(SearchService::Errors::RequestTimedOutException))
        index_params = build_private_index_params
        get(:index, controller_params(index_params, true))
        assert_response(206)
        response = parse_response(@response.body)
        expect(response['tickets'].size).to eq(3)
      end
    end

    it('when ticket_filters is enabled search should throw proper error when search service responds with limit exceeded error') do
      begin
        req_client = Response.new('')
        req_client.status = 500
        req_client.body = SearchService::Errors::RequestTimedOutException
        allow_any_instance_of(Ticket::TicketsController).to(receive(:ember_source?).and_return(true))
        allow_any_instance_of(Filter::TicketEsFilter).to(receive(:initialize).and_raise(SearchService::Errors::DefaultSearchException, "'page' and 'per_page' be lesser than or equal to 10000"))
        index_params = build_private_index_params
        get(:index, controller_params(index_params, true))
        assert_response(206)
        response = parse_response(@response.body)
        expect(response['tickets']).to_not be_empty
      end
    end

    it('advanced filters query hash should be accepted to fetch tickets when ticket_filters is enabled') do
      begin
        ticket_ids = []
        3.times do
          ticket = create_ticket
          (ticket_ids << ticket.id)
        end
        Account.current.enable_created_by_field! # For sideloading schemaless tickets
        allow_any_instance_of(Account).to(receive(:workload_management_enabled?).and_return(true)) # For sideloading schema_less_ticket
        result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids }.to_json
        req_client = Response.new('')
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
        advanced_query_hash = {
          all: [{ condition: 'responder_id', operator: 'is_in', type: 'default', value: ([@agent.id.to_s]) }],
          any: [{ condition: 'status', operator: 'is_in', tye: 'default', value: [2, 3] }]
        }.to_json
        index_params = build_private_index_params(advanced_query_hash: advanced_query_hash)
        get(:index, controller_params(index_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(0).to(eq(response['meta']['offset']))
        expect(false).to(eq(response['meta']['has_next']))
        expect(3).to(eq(response['meta']['count']))
      end
    end

    it('nested_fields in advanced query hash sent with invalid conditions should throw 400') do
      advanced_query_hash = {
        any: [{ condition: 'category', operator: 'is_in', type: 'default', value: ['Hardware'], nested_fields: [{ condition: 'sub_cat', operator: 'is_in', type: 'default', value: ['Computer'] }, { condition: 'item_cat', operator: 'is_in', type: 'default', value: ['Mac'] }] }]
      }.to_json
      index_params = build_private_index_params({advanced_query_hash: advanced_query_hash, fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(400)
    end

    it('nested fields in advanced query hash should be accepted as nested conditions when ticket_filters is enabled') do
      ticket_ids = []
      3.times do
        ticket = create_ticket
        (ticket_ids << ticket.id)
      end
      result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids }.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      advanced_query_hash = {
        any: [{ condition: 'category', operator: 'is_in', type: 'default', value: ['Hardware'], nested_fields: [{ condition: 'sub_category', operator: 'is_in', type: 'default', value: ['Computer'] }, { condition: 'item_category', operator: 'is_in', type: 'default', value: ['Mac'] }] }]
      }.to_json
      index_params = build_private_index_params(advanced_query_hash: advanced_query_hash)
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(0).to(eq(response['meta']['offset']))
      expect(false).to(eq(response['meta']['has_next']))
      expect(3).to(eq(response['meta']['count']))
    end

    it('when fallback is send with default filter it should return db data without count') do
      begin
        index_params = build_private_index_params({filter: 'all_tickets', fallback: 'db'})
        get(:index, controller_params(index_params, true))
        response = parse_response(@response.body)
        expect((response['meta'].to_s).include?('count')).to be_falsey
      end
    end

    it('when fallback is send with advanced query hash it should throw error') do
      begin
        index_params = build_private_index_params({filter: 'all_tickets', fallback: 'db', advanced_query_hash: 'status:4'})
        get(:index, controller_params(index_params, true))
        response = parse_response(@response.body)
        expect(response['errors'].first['message']).to eq('Advanced query hash is not allowed/filter should be a default filter')
      end
    end
    it("index with include stats") do
      index_params = build_private_index_params({include: 'stats', fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.where(:display_id => tkt_json["id"]).first
      pattern = private_index_ticket_pattern(tkt, :include => "stats")
      expect(tkt_json).to match_json_expression(pattern)
    end

    it("index with include department") do
      index_params = build_private_index_params({include: 'department', fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.where(:display_id => tkt_json["id"]).first
      pattern = private_index_ticket_pattern(tkt, :include => "department")
      expect(tkt_json).to match_json_expression(pattern)
    end

    it("index with include responder") do
      index_params = build_private_index_params({include: 'responder', fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.where(:display_id => tkt_json["id"]).first
      pattern = private_index_ticket_pattern(tkt, :include => "responder")
      expect(tkt_json).to match_json_expression(pattern)
    end

    it("index with invalid include value") do
      index_params = build_private_index_params(:include => "test")
      get(:index, controller_params(index_params, true))
      assert_response(400)
      match_json(
        [
          bad_request_error_pattern(
            'include',
            :not_included,
            list: 'requester, stats, tags, requested_for, department, created_by, onboarding_context, offboarding_context, skill, ticket_states, ticket_status, responder, group, itil_ticket, multi_select_values, ticket_additional_data, workspace, xla_score',
            code:  :invalid_value
          )
        ]
      )
    end

    it("index with wrong type include") do
      index_params = build_private_index_params(:include => (["test"]))
      get(:index, controller_params(index_params, true))
      assert_response(400)
      match_json([bad_request_error_pattern("include", :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "String", :given_data_type => "Array", :prepend_msg => :input_received)])
    end

    it("index with responder filter in query hash") do
      tkt = @account.tickets.first
      tkt.responder = @agent
      tkt.save!
      index_params = build_private_index_params({query_hash: [{ condition: 'responder_id', operator: 'is_in', type: 'default', value: ([@agent.id.to_s]) }].to_json, fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_count = @account.tickets.where(:responder_id => @agent.id, :deleted => false, :spam => false).count
      expect(tkt_count).to(eq(response["tickets"].size))
    end

    it("index with department filter in query hash") do
      dept = create_department
      tkt = @account.tickets.first
      tkt.department = dept
      tkt.save!
      ticket_ids = []
      ticket_ids << tkt.id
      result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      index_params = build_private_index_params(:query_hash => [{ :condition => "department_id", :operator => "is_in", :type => "default", :value => ([dept.id.to_s]) }].to_json)
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_count = @account.tickets.where(:department_id => dept.id, :deleted => false, :spam => false).count
      expect(tkt_count).to(eq(response["tickets"].size))
    end

    it("index with only count from es") do
      index_params = build_private_index_params(:only => "count")
      tkt_count = @account.tickets.where(:deleted => false, :spam => false).count
      allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:fetch_count).and_return("total" => tkt_count))
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(tkt_count).to(eq(response["count"]))
    end

    it("index with only count from es for default filter") do
      index_params = build_private_index_params(:filter => "spam", :only => "count")
      tkt_count = @account.tickets.where(:spam => true).count
      allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:fetch_count).and_return("total" => tkt_count))
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(tkt_count).to(eq(response["count"]))
    end

    it("index with only count from es with query hash") do
      tkt = @account.tickets.first
      tkt.responder = @agent
      tkt.save!
      tkt_count = @account.tickets.where(:responder_id => @agent.id, :deleted => false, :spam => false).count
      index_params = build_private_index_params(:only => "count", :query_hash => [{ :condition => "responder_id", :operator => "is_in", :type => "default", :value => ([@agent.id.to_s]) }].to_json)
      allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:fetch_count).and_return("total" => tkt_count))
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(tkt_count).to(eq(response["count"]))
    end

    it("index with only count from db if es fails") do
      index_params = build_private_index_params({only: 'count', fallback: 'db'})
      tkt_count = @account.tickets.where(:deleted => false, :spam => false).count
      expect_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to receive(:fetch_count).and_raise("all_tickets")
      get(:index, controller_params(index_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(tkt_count).to(eq(response["count"]))
    end

    it("index without personalised column view") do
      if @agent.ticket_personalised_columns_view then
        @agent.ticket_personalised_columns_view.destroy
      end
      get(:index, controller_params(build_private_index_params({fallback: 'db'})))
      assert_response(200)
    end

    it("index with personalised column view") do
      cols = { :columns => ({ :requester => 1, :ticket_subject => 2, :display_id => 2, :state => 3, :sla_status => 4, :department_name => 5, :source => 6, :status => 7 }) }
      if (@agent.ticket_personalised_columns_view.nil? or @agent.ticket_personalised_columns_view.blank?) then
        @agent.ticket_personalised_columns_view.new(:data_set => cols).save
      else
        @agent.ticket_personalised_columns_view.first.data_set = cols
        @agent.ticket_personalised_columns_view.first.save
      end
      get(:index, controller_params(build_private_index_params({fallback: 'db'})))
      assert_response(200)
    end

    it("index with personalised column view and custom fields") do
      count = 0
      cols = @account.ticket_fields.map(&:name).each_with_object({}) do |column, res|
        res[column] = count = (count + 1)
      end
      if (@agent.ticket_personalised_columns_view.nil? or @agent.ticket_personalised_columns_view.blank?) then
        @agent.ticket_personalised_columns_view.new(:data_set => ({ :columns => cols })).save
      else
        @agent.ticket_personalised_columns_view.first.data_set = { :columns => cols }
        @agent.ticket_personalised_columns_view.first.save
      end
      get(:index, controller_params(build_private_index_params({fallback: 'db'})))
      assert_response(200)
    end

    it("index with personalised column view and custom nested fields") do
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      create_dependent_custom_field(["test_custom_country", "test_custom_state", "test_custom_city"])
      count = 0
      fields = (@account.ticket_fields.map(&:name) + @account.nested_ticket_fields.map(&:name))
      cols = fields.each_with_object({}) do |column, res|
        res[column] = count = (count + 1)
      end
      if @agent.ticket_personalised_columns_view.nil? or @agent.ticket_personalised_columns_view.blank?
        @agent.ticket_personalised_columns_view.new(:data_set => ({ :columns => cols })).save
      else
        @agent.ticket_personalised_columns_view.first.data_set = { columns: cols }
        @agent.ticket_personalised_columns_view.first.save
      end
      get(:index, controller_params(build_private_index_params({fallback: 'db'})))
      assert_response(200)
      @account.ticket_fields.all_custom_fields.each(&:destroy)
    end

    it('index with custom lookup field pagination') do
      allow_any_instance_of(Account).to receive(:ticket_lookup_field?).and_return(true)
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
      @primary_ws = Workspace.primary_workspace
      @primary_ws.make_current
      stub_private_api
      local_ent_data = dummy_lego_entity_data(form_options: { 'fs_identity_fields' => 'identity', 'unique_attributes' => 'name' })
      dummy_bo = Account.current.business_objects.new.tap do |business_object|
        business_object.lego_entity_id = local_ent_data['id']
        business_object.title = local_ent_data['title']
        business_object.id_field = true
        business_object.last_updated_user_id = Account.current.users.first.id
        business_object.save
      end
      local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
      local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2, field_options: {
          'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' } )
      local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 3 )
      local_ent_data['fields'] ||= []
      local_ent_data['fields'].push(local_ent_fld_data1, local_ent_fld_data2, local_ent_fld_data3)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = []
      (1..11).each do |i|
        local_records_data.push(dummy_entity_records_data(data: { 'bo_display_id' => i, 'lookup' => i, 'identity' => "dummy_id_text_#{i}" } ))
      end
      LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(LookupFields::ViewHandler).to receive(:load_bo).and_return(local_entity)
      bo_id = dummy_bo.id
      lookup_field = create_lookup_field(Workspace.primary_workspace_display_id, "bo_#{bo_id}", { bo_id: bo_id.to_s })
      create_ticket_field_mapping(@account.id, { workspace_id: @primary_ws.display_id })
      Workspace.current.ticket_fields.reload
      (1..11).each do |i|
        create_ticket(custom_field: { lookup_field.name => i})
      end
      cols = { columns: ({ requester: 1, ticket_subject: 2, display_id: 2, state: 3, sla_status: 4, department_name: 5, source: 6, status: 7 }) }
      cols[lookup_field.name] = 8
      @agent.ticket_personalised_columns_view.destroy
      @agent.ticket_personalised_columns_view.new(data_set: ({ columns: cols }), workspace_id: @primary_ws.id).save
      stub_const('Itil::BusinessObject::BoConstants::RECORD_PAGE_COUNT', 5)
      get(:index, controller_params(build_private_index_params({fallback: 'db'})))
      expect(LookupFields::ViewHandler).to have_received(:load_bo).at_least(3).times
    end

    it("index with include responder for non ember accounts") do
      index_params = build_private_index_params({filter: 'new_and_my_open', include: 'responder', fallback: 'db'})
      get(:index, controller_params(index_params, true))
      assert_response(200)
    end

    it("index with global access") do
      ci_role = create_ticket_restricted_role
      @accessible_workspace = Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role.id }] }
        ]
      }
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      scope = { :tickets_scope => User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] }
      privilege = ["manage_tickets", "edit_ticket_properties"]
      user = add_agent_with_privilege_scope(privilege, scope)
      create_ticket
      @request.env["HTTP_AUTHORIZATION"] = set_authorization(user.single_access_token)
      get(:index, controller_params(build_private_index_params({fallback: 'db'})))
      assert_response(200)
      response = parse_response(@response.body)
      assert_operator(response["meta"]["editable_ids"].size, :>, 0)
    ensure
      login_as_ticket_agent
      create_priority_matrix.destroy
    end

    it("index with group access") do
      @accessible_workspace = Workspace.primary_workspace.make_current
      ci_role = create_role({ privilege_list: %W(manage_tickets edit_ticket_properties),  modules_scope: ({ assigned_tickets: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }) })
      ws_info = {
        workspace_info: [
          { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      create_ticket
      @request.env['HTTP_AUTHORIZATION'] = set_authorization(agent.single_access_token)
      get(:index, controller_params(build_private_index_params({ workspace_id: @accessible_workspace.display_id, fallback: 'db' })))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['meta']['editable_ids'].size).to(eq(Workspace.primary_workspace.tickets.map(&:display_id).count))
    ensure
      login_as_ticket_agent
    end

    private

    def set_authorization(access_token)
      ActionController::HttpAuthentication::Basic.encode_credentials(access_token, "X")
    end

    def clear_custom_fields_and_cache
      clear_custom_fields
      @account.clear_all_ticket_custom_fields
    end

    def clear_custom_fields
      @account.ticket_fields.all_custom_fields.each(&:destroy)
    end

    def create_custom_dependent_field_and_ticket
      clear_custom_fields_and_cache
      field_choices = [
        { 'label' => 'Australia &', 'position' => '0', 'nested_options' => [
          { 'label' => 'New South Wales &',
            'position' => '0',
            'nested_options' => [{ 'label' => 'Sydney &', 'position' => '0' }] },
          { 'label' => 'Queensland',
            'position' => '0',
            'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0' }] }
        ] },
        { 'label' => 'USA', 'position' => '0', 'nested_options' => [
          { 'label' => 'California',
            'position' => '0',
            'nested_options' =>
            [
              { 'label' => 'Burlingame', 'position' => '0' },
              { 'label' => 'Los Angeles', 'position' => '0' },
            ] },
          { 'label' => 'Texas',
            'position' => '0',
            'nested_options' =>
            [
              { 'label' => 'Houston', 'position' => '0' },
              { 'label' => 'Dallas', 'position' => '0' }
            ] }
        ] }
      ]
      create_dependent_custom_field(['test_custom_country_&', 'test_custom_state_&', 'test_custom_city_&'], field_choices: field_choices)
      create_ticket(:custom_field => ({ "#{"test_custom_country_&".downcase}_#{@account.id}" => "Australia &", "#{"test_custom_state_&".downcase}_#{@account.id}" => "New South Wales &", "#{"test_custom_city_&".downcase}_#{@account.id}" => "Sydney &" }))
    end

    def login_as_ticket_agent
      primary_ws = Workspace.primary_workspace
      test_role = Role.find_by(name: 'IT Agent')
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      add_test_esm_agent(@account, ws_info)
      # ci_role = create_ticket_restricted_role
      # @accessible_workspace = Workspace.primary_workspace.make_current
      # ws_info = {
      #   workspace_info: [
      #     { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role.id }] }
      #   ]
      # }
      # @esm_agent = add_test_esm_agent(@account, ws_info)
      log_in(@agent)
    end
  end
end
