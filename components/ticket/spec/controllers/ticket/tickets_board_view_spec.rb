
require("sidekiq/testing")
require_relative '../../spec_helper'
module Ticket
  RSpec.describe TicketsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::TicketsPrivateApiHelper)
    include(::FulfillServiceRequestTestHelper)
    include(::Board::TicketBoardsTestHelper)
    include(::Ticket::TicketFieldsTestHelper)
    before do
      setup
      common_setup
    end

    class Response
      attr_accessor :code, :body, :status

      def initialize(code = 200, body = {}, status = 200)
        @code = code
        @body = body
        @status = status
      end
    end

    def common_setup
      @account.reload
      stub_private_api
    end
    def build_view_params(params = {})
      params_hash = { :include => ((params[:include] or "responder,group")), :order_by => ((params[:order_by] or "created_at")), :order_type => ((params[:order_type] or "desc")), :page => ((params[:page] or "1")), :per_page => ((params[:per_page] or "30")), :query_hash => ((params[:query_hash] or "[]")), :version => "_" }
      params_hash[:only] = params[:only] if params[:only]
      params_hash[:board_id] = params[:board_id] if params[:board_id]
      params_hash[:column_id] = params[:column_id] if params[:column_id]
      params_hash
    end
    it('test board view and verify outgoing email failure field in the response') do
      ticket = create_ticket
      ticket.header_info[:email_notification_failure] = true
      ticket.schema_less_ticket.save(validate: false)
      view_params = build_view_params(include: 'responder')
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
      record = parse_response(response.body)['tickets'].find { |t| t['display_id'] == ticket.display_id }
      assert_equal true, record['email_failure']
    ensure
    end
    it("board view with include responder") do
      view_params = build_view_params(:include => "responder")
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.where(:display_id => tkt_json["id"]).first
      pattern = private_board_view_ticket_pattern(tkt, :include => "responder")
      expect(tkt_json).to match_json_expression(pattern)
    end
    it("board view with include responder esm") do
      begin
        (view_params = build_view_params(include: 'responder')
        get(:board_view, controller_params(view_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        tkt_json = response["tickets"].first
        tkt = @account.tickets.where(:display_id => tkt_json["id"]).first
        pattern = private_board_view_ticket_pattern(tkt, :include => "responder")
        expect(tkt_json).to match_json_expression(pattern))
      ensure

      end
    end
    it("board view with include group") do
      view_params = build_view_params(:include => "group")
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.where(:display_id => tkt_json["id"]).first
      pattern = private_board_view_ticket_pattern(tkt, :include => "group")
      expect(tkt_json).to match_json_expression(pattern)
    end
    it("board view with include stats") do
      view_params = build_view_params(:include => "stats")
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.find_by(:display_id => tkt_json["id"])
      pattern = private_board_view_ticket_pattern(tkt, :include => "stats")
      expect(tkt_json).to match_json_expression(pattern)
    end
    it("board view with include stats") do
      view_params = build_view_params(:include => "ticket_status")
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.find_by(:display_id => tkt_json["id"])
      pattern = private_board_view_ticket_pattern(tkt, :include => "ticket_status")
      expect(tkt_json).to match_json_expression(pattern)
    end
    it("board view with include requester") do
      view_params = build_view_params(:include => "requester")
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_json = response["tickets"].first
      tkt = @account.tickets.where(:display_id => tkt_json["id"]).first
      pattern = private_board_view_ticket_pattern(tkt, :include => "requester")
      pattern[:requester].delete(:avatar_url)
      expect(tkt_json).to match_json_expression(pattern)
    end
    it("board view with invalid include value") do
      view_params = build_view_params(:include => "test")
      get(:board_view, controller_params(view_params, true))
      assert_response(400)
      match_json([bad_request_error_pattern("include", :not_included, :list => "responder, group, requester, ticket_status, stats", :code => :invalid_value)])
    end
    it("board view with wrong type include") do
      view_params = build_view_params(:include => (["test"]))
      get(:board_view, controller_params(view_params, true))
      assert_response(400)
      match_json([bad_request_error_pattern("include", :datatype_mismatch, :code => :datatype_mismatch, :expected_data_type => "String", :given_data_type => "Array", :prepend_msg => :input_received)])
    end
    it("board view with responder filter in query hash") do
      tkt = @account.tickets.first
      tkt.responder = @agent
      tkt.save!
      view_params = build_view_params(:query_hash => [{ :condition => "responder_id", :operator => "is_in", :type => "default", :value => ([@agent.id.to_s]) }].to_json)
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_count = @account.tickets.where(:responder_id => @agent.id, :deleted => false, :spam => false).count
      expect(tkt_count).to(eq(response["tickets"].size))
    end
    it("board view with department filter in query hash") do
      dept = @account.departments.sample
      tkt = @account.tickets.first
      tkt.department = dept
      tkt.save!
      view_params = build_view_params(:query_hash => [{ :condition => "department_id", :operator => "is_in", :type => "default", :value => ([dept.id.to_s]) }].to_json)
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      tkt_count = @account.tickets.where(:department_id => dept.id, :deleted => false, :spam => false).count
      expect(tkt_count).to(eq(response["tickets"].size))
    end
    it("board view with tag filter in query hash with ES") do
      @account.tags.destroy_all
      tag = FactoryBot.create(:tag, name: 'testkanbantag1')
      ticket_ids = []
      3.times do
        ticket = create_ticket
        FactoryBot.create(:tag_uses, tag_id: tag.id, taggable_type: 'Helpdesk::Ticket', taggable_id: ticket.id)
        (ticket_ids << ticket.id)
      end
      result_hash = { total: 3, results: ticket_ids }.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      view_params = build_view_params(query_hash: [{ condition: 'tags', operator: 'is_in', type: 'default', value: (['testkanbantag1']) }].to_json, include: 'responder, group, requester, ticket_status, stats')
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['tickets'].size).to(eq(3))
      expect(0).to(eq(response['meta']['offset']))
      expect(false).to(eq(response['meta']['has_next']))
    end
    it("board view with custom field in query hash") do
      create_custom_field_dropdown("custom_dd", ["First Choice", "Second Choice"])
      view_params = build_view_params(:query_hash => [{ :condition => "custom_dd", :operator => "is_in", :type => "custom_field", :value => (["First Choice"]) }].to_json)
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
    end
    it("board view with only count") do
      view_params = build_view_params(:only => "count")
      tkt_count = @account.tickets.where(:deleted => false, :spam => false).count
      allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:fetch_count).and_return("total" => tkt_count))
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(tkt_count).to(eq(response["count"]))

    end
    it("board view with order") do
      expected_order = @account.tickets.select(:display_id).where(:spam => 0, :deleted => 0).permissible(@agent).order(:created_at => :desc).limit(30).map do |t|
        t.display_id
      end
      view_params = build_view_params(:order_by => "created_at", :order_type => "desc")
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
      response = parse_response(@response.body)
    end
    it("board view custom sort") do
      10.times { create_ticket }
      board = create_ticket_board
      column_id = @account.ticket_statuses.sample.status_id
      per_page = 10
      tickets = @account.tickets.select(:display_id).where(:spam => 0, :deleted => 0).permissible(@agent).order("RAND()").limit(per_page)
      card_order = tickets.map { |t| t.display_id }
      column = board.columns.create(:column_id => column_id, :card_order => card_order)
      view_params = build_view_params(:page => 1, :per_page => per_page, :board_id => board.id, :column_id => column_id)
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(per_page).to(eq(response['tickets'].size))
      expect(card_order).to(eq(response['tickets'].map { |t| t['display_id'] }))
    end
    it("board view custom sort for default board") do
      @agent.make_current
      board = (User.current.agent.default_boards.find_by(:name => "my_board") or seed_default_ticket_board("my_board"))
      column_id = @account.ticket_statuses.sample.status_id
      per_page = 10
      tickets = @account.tickets.select(:display_id).where(:spam => 0, :deleted => 0).permissible(@agent).order("RAND()").limit(per_page)
      card_order = tickets.map { |t| t.display_id }
      board.columns.destroy_all if board.columns.any?
      column = board.columns.create(:column_id => column_id, :card_order => card_order)
      view_params = build_view_params(:page => 1, :per_page => per_page, :board_id => board.name, :column_id => column_id)
      get(:board_view, controller_params(view_params, true))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['tickets'].size).to(eq(3))
      expect(card_order).to(eq(response["tickets"].map { |t| t["display_id"] }))
    end
    it("my ticket board method") do
      user = User.first
      key = MemcacheKeys.multi_key(:user_ticket_boards, Account.current.id, user.id)
      MemcacheKeys.delete_from_cache(key)
      Board::TicketBoard.my_ticket_boards(user)
      MemcacheKeys.delete_from_cache(key)
      Board::TicketBoard.my_ticket_boards(user)

    end
    it("board filter validation") do
      allow_any_instance_of(Board::FilterValidation).to(receive(:workspace_id).and_return(0))
      board = Board::FilterValidation.new({})
      board.safe_send(:workspace_presence)
      allow_any_instance_of(Account).to(receive(:workspaces_from_cache_by_display_ids).and_return(1 => 1))
      allow_any_instance_of(Board::FilterValidation).to(receive(:workspace_id).and_return(1))
      board.safe_send(:workspace_presence)

    end

    it('kanban board view custom sort with filter v2 config and search-service call skipped with action param') do
      begin
        board = create_ticket_board
        column_id = @account.ticket_statuses.sample.status_id
        date_string = Time.zone.now.to_s
        3.times do
          create_ticket({ subject: date_string, status: column_id, account_id: @account.id })
        end
        per_page = 10
        tickets = @account.tickets.select(:display_id).where(spam: 0, deleted: 0).permissible(@agent).order('RAND()').limit(per_page)
        card_order = tickets.map { |t| t.display_id }
        board.columns.create(column_id: column_id, card_order: card_order)
        view_params = build_view_params(page: 1, per_page: per_page, board_id: board.id, column_id: column_id)
        view_params[:action] = 'board_view'
        get(:board_view, controller_params(view_params, true))
        assert_response(200)
        response = parse_response(@response.body)
        expect(tickets.size).to(eq(response['tickets'].size))
        expect(card_order).to(eq(response['tickets'].map { |t| t['display_id'] }))
      ensure
      end
    end

    it('assert fail - kanban board view custom sort with filter v2 config and search-service') do
      @account.tags.destroy_all
      column_id = @account.ticket_statuses.sample.status_id
      tag = FactoryBot.create(:tag, name: 'testkanbantag1')
      ticket_ids = []
      date_string = Time.zone.now.to_s
      3.times do
        ticket = create_ticket({ subject: date_string, status: column_id, account_id: @account.id })
        FactoryBot.create(:tag_uses, tag_id: tag.id, taggable_type: 'Helpdesk::Ticket', taggable_id: ticket.id)
        (ticket_ids << ticket.id )
      end

      per_page = 10
      board = create_ticket_board
      tickets = @account.tickets.select(:display_id).where(spam: 0, deleted: 0).permissible(@agent).order('RAND()').limit(per_page)
      card_order = tickets.map { |t| t.display_id }
      board.columns.create(column_id: column_id, card_order: card_order)
      result_hash = { 'total' => 3, 'results' => ticket_ids }.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      view_params = build_view_params(query_hash: [{ condition: 'tags', operator: 'is_in', type: 'default', value: (['testkanbantag1']) }].to_json, include: 'responder, group, requester, ticket_status, stats')
      get(:board_view, controller_params(view_params, true))

      assert_response(200)
      response = parse_response(@response.body)
      expect(card_order).not_to(eq(response['tickets'].map { |t| t['display_id'] }))
    end
end
end
