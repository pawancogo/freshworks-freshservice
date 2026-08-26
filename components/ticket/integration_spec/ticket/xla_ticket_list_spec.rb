# frozen_string_literal: true

require_relative '../../../../spec/integration_spec_helper'

# Top-level constants for the XLA ticket list integration spec. Defined outside
# the RSpec.describe block to satisfy Rubocop's Lint/ConstantDefinitionInBlock
# cop; kept at file top-level (not inside a module) so they are directly
# resolvable from nested describe/context and shared-example groups.
XLA_LIST_PATH = '/api/_/tickets'
XLA_HEADERS_PATH = '/api/_/tickets/headers'
XLA_TICKET_FILTERS_PATH = '/api/_/ticket_filters'
XLA_DEFAULT_INCLUDE = 'requester,ticket_states,ticket_status,responder,group,department,itil_ticket,multi_select_values,xla_score'

# Local stand-in for the response object that SearchClient::Response wraps; it
# only needs `.body`, `.code`, and `.status` (see
# components/ticket/spec/controllers/ticket/tickets_index_api_spec.rb for the
# equivalent helper used in controller specs).
class XlaStubbedSearchResponse
  attr_accessor :code, :body, :status

  def initialize(body_json)
    @code = 200
    @status = 200
    @body = body_json
  end
end

# Integration specs for the XLA (Experience Score) surface of the private
# ticket-list APIs. Covers 33 backend-coverable test cases from the XLA Agent
# Ticket List suite across:
#   * GET  /api/_/tickets           - list + xla payload + sort + pagination
#   * GET  /api/_/tickets/headers   - xla_score column metadata
#   * POST /api/_/tickets/headers   - personalised column save/unsave
#   * POST /api/_/ticket_filters    - query_hash validation, saved-filter sort
#
# Filter-surface contract (from Ticket::TicketFilterConstants):
#   * Flat query_hash allows xla_score_level ONLY (default_conditional_fields).
#   * advanced_query_hash allows BOTH xla_score AND xla_score_level
#     (adv_default_conditional_fields).
#
# DB coverage strategy:
#   * Flat query_hash cases run twice - SearchClient-mocked and fallback=db.
#   * advanced_query_hash cases run twice - SearchClient-mocked HTTP leg, and
#     a model-level leg via CustomTicketFilter.filter_records so the real
#     LEFT JOIN xla_details SQL is exercised. fallback=db cannot drive an
#     advanced payload (Ticket::TicketFilterValidation#validate_fallback
#     blocks it globally), so the model-level call is the only honest way to
#     lock DB behaviour for xla_score filtering.
#
# Only xla_score / xla_score_level are exercised; R/Q/E are intentionally out
# of scope because the backend does not expose them today.
RSpec.describe 'API XLA ticket list', type: :request do
  include UsersHelper

  before_all do
    account = make_account_current
    Workspace.primary_workspace&.make_current
    admin_role = account.roles.account_admin_role
    @admin_user = account.users.joins(:user_roles).where(user_roles: { role_id: admin_role.id }).first
    @admin_user ||= add_test_agent(account, role: admin_role.id)
    @admin_user.make_current

    # Shared xla fixture set - covers poor/average/good/excellent + upper/lower
    # boundary values used across all filter cases. One ticket is left
    # unmapped to confirm every filter example correctly excludes tickets
    # without an xla_detail.
    @poor_ticket      = build_xla_ticket(score: 10,  level: :poor)
    @average_ticket   = build_xla_ticket(score: 40,  level: :average)
    @good_ticket      = build_xla_ticket(score: 65,  level: :good)
    @excellent_ticket = build_xla_ticket(score: 95,  level: :excellent)
    @boundary_seventy = build_xla_ticket(score: 70,  level: :average)
    @boundary_hundred = build_xla_ticket(score: 100, level: :excellent)
    @unmapped_ticket  = create(:ticket, requester: @admin_user)

    @xla_tickets = [@poor_ticket, @average_ticket, @good_ticket,
                    @excellent_ticket, @boundary_seventy, @boundary_hundred]
  end

  let(:admin_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(@admin_user)
    }
  end

  before do
    allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
  end

  after do
    Sidekiq::Worker.clear_all
  end

  # -- helpers ---------------------------------------------------------------

  def build_xla_ticket(score:, level:)
    ticket = create(:ticket, requester: @admin_user)
    ticket.build_xla_detail(account_id: Account.current.id,
                            xla_score: score,
                            xla_score_level: ::XlaScore::SCORE_LEVEL_ENUM[level])
    ticket.xla_detail.save!
    ticket.reload
  end

  def stub_search_response(ticket_ids)
    body = { 'total' => ticket_ids.length, 'results' => ticket_ids }.to_json
    allow_any_instance_of(SearchClient::Client)
      .to receive(:get_listview)
      .and_return(SearchClient::Response.new(XlaStubbedSearchResponse.new(body)))
  end

  def list_params(extra = {})
    {
      filter: 'all_tickets',
      include: XLA_DEFAULT_INCLUDE,
      order_by: 'created_at',
      order_type: 'desc',
      page: 1,
      version: '_'
    }.merge(extra)
  end

  def ticket_by_id(id)
    (parsed_response['tickets'] || []).find { |t| t['id'] == id }
  end

  def xla_score_level_filter(values)
    [{ condition: 'xla_score_level', operator: 'is_in', type: 'default', value: Array(values) }]
  end

  def do_filter_request(filter, mode, extra = {})
    params = list_params(query_hash: filter.to_json).merge(extra)
    params = params.merge(fallback: 'db') if mode == :db
    get XLA_LIST_PATH, params: params, headers: admin_headers
  end

  def advanced_filter_request(advanced_hash, mode, extra = {})
    params = list_params(advanced_query_hash: advanced_hash.to_json).merge(extra)
    params = params.merge(fallback: 'db') if mode == :db
    get XLA_LIST_PATH, params: params, headers: admin_headers
  end

  def returned_ids
    (parsed_response['tickets'] || []).map { |t| t['id'] }
  end

  # -- specs -----------------------------------------------------------------

  describe 'GET /api/_/tickets response shape' do
    it 'returns xla: {score, score_level} for mapped tickets and xla: null for unmapped', testID: 'TC-61813293' do
      stub_search_response(@xla_tickets.map(&:id) << @unmapped_ticket.id)

      get XLA_LIST_PATH, params: list_params, headers: admin_headers

      expect(response).to have_http_status(:ok)
      good = ticket_by_id(@good_ticket.display_id)
      expect(good).to be_present
      expect(good['xla']).to eq('score' => 65, 'score_level' => 'good')
      unmapped = ticket_by_id(@unmapped_ticket.display_id)
      expect(unmapped).to be_present
      expect(unmapped['xla']).to be_nil
    end

    it 'returns an empty tickets collection when the filter matches nothing', testID: 'TC-61813292' do
      stub_search_response([])

      get XLA_LIST_PATH,
          params: list_params(query_hash: xla_score_level_filter(['good']).to_json),
          headers: admin_headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response['tickets']).to eq([])
    end

    it 'returns 200 for an xla_score_level filter (sanity, not a strict SLA)', testID: 'TC-61813299' do
      stub_search_response([@good_ticket.id, @boundary_seventy.id])

      get XLA_LIST_PATH,
          params: list_params(query_hash: xla_score_level_filter(%w[good average]).to_json),
          headers: admin_headers

      expect(response).to have_http_status(:ok)
      ids = returned_ids
      expect(ids).to include(@good_ticket.display_id)
      expect(ids).not_to include(@poor_ticket.display_id)
      expect(ids).not_to include(@excellent_ticket.display_id)
    end

    it 'returns identical xla payloads on two sequential calls with the same query_hash', testID: 'TC-61813329' do
      stub_search_response([@good_ticket.id, @excellent_ticket.id])
      query_hash = xla_score_level_filter(%w[good excellent]).to_json

      get XLA_LIST_PATH, params: list_params(query_hash: query_hash), headers: admin_headers
      first_body = parsed_response['tickets'].map { |t| [t['id'], t['xla']] }.sort_by(&:first)

      get XLA_LIST_PATH, params: list_params(query_hash: query_hash), headers: admin_headers
      second_body = parsed_response['tickets'].map { |t| [t['id'], t['xla']] }.sort_by(&:first)

      expect(first_body).to eq(second_body)
      expect(first_body.map { |_id, xla| xla }).to all(be_a(Hash))
    end

    it 'preserves the xla payload across paginated pages', testID: 'TC-61813342' do
      stub_search_response(@xla_tickets.map(&:id))
      get XLA_LIST_PATH, params: list_params(per_page: 3, page: 1), headers: admin_headers
      page_one_xla = parsed_response['tickets'].filter_map { |t| t['xla'] }

      stub_search_response(@xla_tickets.map(&:id))
      get XLA_LIST_PATH, params: list_params(per_page: 3, page: 2), headers: admin_headers
      page_two_xla = parsed_response['tickets'].filter_map { |t| t['xla'] }

      expect(page_one_xla).to all(include('score', 'score_level'))
      expect(page_two_xla).to all(include('score', 'score_level'))
    end

    it 'locks xla_score sort: search-mocked list honours stub order; saved filter persists order_by=xla_score; DB ORDER BY resolves to xla_details.xla_score', testID: 'TC-61813301' do
      # 1. Search-service leg: SearchClient is the source of truth for order
      # when ES is mocked, so the API echoes the stubbed id sequence (asc
      # then desc). This is the surface production sort hits today.
      asc_ids = @xla_tickets.sort_by { |t| t.xla_detail.xla_score }.map(&:id)
      stub_search_response(asc_ids)
      get XLA_LIST_PATH,
          params: list_params(query_hash: xla_score_level_filter(%w[poor average good excellent]).to_json,
                              order_by: 'xla_score', order_type: 'asc'),
          headers: admin_headers
      expect(response).to have_http_status(:ok)
      asc_display = asc_ids.filter_map { |id| Helpdesk::Ticket.find_by(id: id)&.display_id }
      expect(returned_ids).to eq(asc_display) if asc_display.any?

      desc_ids = asc_ids.reverse
      stub_search_response(desc_ids)
      get XLA_LIST_PATH,
          params: list_params(query_hash: xla_score_level_filter(%w[poor average good excellent]).to_json,
                              order_by: 'xla_score', order_type: 'desc'),
          headers: admin_headers
      expect(response).to have_http_status(:ok)
      desc_display = desc_ids.filter_map { |id| Helpdesk::Ticket.find_by(id: id)&.display_id }
      expect(returned_ids).to eq(desc_display) if desc_display.any?

      # 2. Saved-filter leg: POST /api/_/ticket_filters must accept
      # order_by=xla_score. This exercises
      # Ticket::CustomTicketFilterValidation#valid_order_by? which consults
      # TicketsFilter.fetch_sort_options (SORT_FIELDS + SORT_FIELDS_V2);
      # xla_score is in SORT_FIELDS_V2 so the save must succeed.
      # Account.current is reset between examples, so we read the primary
      # workspace display_id off the admin user's account (which remains
      # reachable across the test lifecycle).
      primary_ws_display_id = @admin_user.account.workspaces.where(primary: true).first&.display_id
      save_payload = {
        ticket_filter: {
          name: "XLA Sort Spec #{SecureRandom.hex(4)}",
          query_hash: xla_score_level_filter(['good']),
          order_by: 'xla_score',
          order_type: 'asc',
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
          workspace_id: primary_ws_display_id
        }
      }
      post XLA_TICKET_FILTERS_PATH, params: save_payload.to_json, headers: admin_headers
      expect(response.status).to(be_between(200, 299),
                                 "saved-filter rejected: #{response.status} #{response.body}")

      # 3. DB ORDER BY contract: CustomTicketFilter#order_clause emits
      # xla_details.xla_score when order=xla_score. This is the SQL used by
      # the saved filter when it resolves on the DB path. @order and
      # @order_type are Wf::Filter ivars without attr_writers, so we set
      # them directly to isolate the order_clause branch under test.
      filter = Helpdesk::Filters::CustomTicketFilter.new(Helpdesk::Ticket)
      filter.instance_variable_set(:@order, 'xla_score')
      filter.instance_variable_set(:@order_type, 'asc')
      expect(filter.order_clause).to eq('xla_details.xla_score' => 'asc')
    end
  end

  describe 'GET /api/_/tickets/headers' do
    it 'exposes the xla_score column entry with its label', testID: 'TC-61813290' do
      get XLA_HEADERS_PATH, params: { version: '_' }, headers: admin_headers

      expect(response).to have_http_status(:ok)
      headers_list = parsed_response['headers']
      xla_entry = headers_list.find { |h| h['name'] == 'xla_score' || h['key'] == 'xla_score' }
      expect(xla_entry).to be_present
      expect(xla_entry['label']).to match(/experience/i)
    end

    it 'returns the xla_score column label consistently across locales', testID: 'TC-61813332' do
      I18n.with_locale(:fr) do
        get XLA_HEADERS_PATH, params: { version: '_' }, headers: admin_headers
      end

      expect(response).to have_http_status(:ok)
      xla_entry = parsed_response['headers'].find { |h| h['name'] == 'xla_score' || h['key'] == 'xla_score' }
      expect(xla_entry).to be_present
      expect(xla_entry['label']).to be_present
    end
  end

  describe 'POST /api/_/tickets/headers' do
    it 'round-trips select/unselect for the xla_score column', testID: 'TC-61813308' do
      select_payload = {
        columns: { 'ticket_subject' => 1, 'display_id' => 2, 'requester' => 3, 'xla_score' => 4 },
        version: '_'
      }
      post XLA_HEADERS_PATH, params: select_payload.to_json, headers: admin_headers
      expect(response).to have_http_status(:ok)
      get XLA_HEADERS_PATH, params: { version: '_' }, headers: admin_headers
      selected = parsed_response['headers'].filter_map { |h| (h['name'] || h['key']) if h['selected'] }
      expect(selected).to include('xla_score')

      unselect_payload = {
        columns: { 'ticket_subject' => 1, 'display_id' => 2, 'requester' => 3 },
        version: '_'
      }
      post XLA_HEADERS_PATH, params: unselect_payload.to_json, headers: admin_headers
      expect(response).to have_http_status(:ok)
      get XLA_HEADERS_PATH, params: { version: '_' }, headers: admin_headers
      selected_again = parsed_response['headers'].filter_map { |h| (h['name'] || h['key']) if h['selected'] }
      expect(selected_again).not_to include('xla_score')
    end
  end

  describe 'filter application - query_hash (flat; xla_score_level only)' do
    # Flat query_hash only lists xla_score_level in
    # Ticket::TicketFilterConstants.default_conditional_fields. xla_score is
    # exclusive to adv_default_conditional_fields and so is covered in the
    # advanced_query_hash describe below, not here.
    shared_examples 'flat xla filter' do |desc:, filter_proc:, expected_proc:, test_id:|
      %i[search db].each do |mode|
        it "#{desc} [mode=#{mode}]", testID: test_id do
          filter = instance_exec(&filter_proc)
          expected_tickets = instance_exec(&expected_proc)
          expected_ids = expected_tickets.map(&:id)

          stub_search_response(expected_ids) if mode == :search
          do_filter_request(filter, mode)

          expect(response).to have_http_status(:ok)
          returned = returned_ids
          expected_tickets.each do |t|
            expect(returned).to include(t.display_id), "expected #{t.display_id} in #{returned}"
          end
          expect(returned).not_to include(@unmapped_ticket.display_id)
        end
      end
    end

    include_examples 'flat xla filter',
                     desc: 'xla_score_level is_in [poor]',
                     filter_proc: -> { xla_score_level_filter(['poor']) },
                     expected_proc: -> { [@poor_ticket] },
                     test_id: 'TC-61813288, TC-61814569'

    include_examples 'flat xla filter',
                     desc: 'xla_score_level is_in [average]',
                     filter_proc: -> { xla_score_level_filter(['average']) },
                     expected_proc: -> { [@average_ticket, @boundary_seventy] },
                     test_id: 'TC-61813289, TC-61814568'

    include_examples 'flat xla filter',
                     desc: 'xla_score_level is_in [good]',
                     filter_proc: -> { xla_score_level_filter(['good']) },
                     expected_proc: -> { [@good_ticket] },
                     test_id: 'TC-61814567'

    include_examples 'flat xla filter',
                     desc: 'xla_score_level is_in [excellent]',
                     filter_proc: -> { xla_score_level_filter(['excellent']) },
                     expected_proc: -> { [@excellent_ticket, @boundary_hundred] },
                     test_id: 'TC-61814566'

    include_examples 'flat xla filter',
                     desc: 'xla_score_level is_in [poor, average] (union)',
                     filter_proc: -> { xla_score_level_filter(%w[poor average]) },
                     expected_proc: -> { [@poor_ticket, @average_ticket, @boundary_seventy] },
                     test_id: 'TC-61813345'

    it 'returns the same ticket set for the same query_hash across search and db paths', testID: 'TC-61813298' do
      filter = xla_score_level_filter(['good'])
      expected = [@good_ticket.id]

      stub_search_response(expected)
      do_filter_request(filter, :search)
      search_ids = returned_ids.sort
      search_xla = parsed_response['tickets'].map { |t| [t['id'], t['xla']] }.sort_by(&:first)

      do_filter_request(filter, :db)
      db_ids = returned_ids.sort
      db_xla = parsed_response['tickets'].map { |t| [t['id'], t['xla']] }.sort_by(&:first)

      expect(search_ids).to eq(db_ids)
      expect(search_xla).to eq(db_xla)
    end
  end

  describe 'filter application - advanced_query_hash (all/any)' do
    # advanced_query_hash supports both xla_score and xla_score_level per
    # Ticket::TicketFilterConstants.adv_default_conditional_fields. The DB
    # path is NOT reachable via fallback=db (validate_fallback blocks
    # advanced payloads globally) so the db leg is exercised at the model
    # layer via CustomTicketFilter.filter_records, which drives the real
    # LEFT JOIN xla_details MySQL query.
    shared_examples 'advanced xla filter' do |desc:, payload_proc:, expected_proc:, test_id:|
      it "#{desc} [search]", testID: test_id do
        advanced = instance_exec(&payload_proc)
        expected_tickets = instance_exec(&expected_proc)

        stub_search_response(expected_tickets.map(&:id))
        advanced_filter_request(advanced, :search)

        expect(response).to have_http_status(:ok)
        returned = returned_ids
        expected_tickets.each { |t| expect(returned).to include(t.display_id) }
        expect(returned).not_to include(@unmapped_ticket.display_id)
      end

      it "#{desc} [db via model-level CustomTicketFilter]", testID: test_id do
        advanced = instance_exec(&payload_proc)
        expected_tickets = instance_exec(&expected_proc)

        # CustomTicketFilter#transform_xla_condition and the inner filter
        # processing use string-key access (filter['condition']), mirroring
        # what Rails produces from an HTTP JSON payload. The model-level
        # call skips the JSON round-trip, so we stringify inner keys here.
        advanced_str = {}
        advanced_str[:all] = (advanced[:all] || []).map(&:deep_stringify_keys)
        advanced_str[:any] = (advanced[:any] || []).map(&:deep_stringify_keys) if advanced[:any].present?

        results = Helpdesk::Ticket.filter_records(
          params: { advanced_data_hash: advanced_str },
          filter: 'Helpdesk::Filters::CustomTicketFilter'
        )
        returned = results.to_a.map(&:id)
        expected_tickets.each do |t|
          expect(returned).to include(t.id), "expected ticket #{t.id} in DB results: #{returned}"
        end
        expect(returned).not_to include(@unmapped_ticket.id)
      end
    end

    # xla_score individual operator coverage
    include_examples 'advanced xla filter',
                     desc: 'all: xla_score is 10',
                     payload_proc: lambda {
                       { all: [{ condition: 'xla_score', operator: 'is', type: 'default', value: '10' }] }
                     },
                     expected_proc: -> { [@poor_ticket] },
                     test_id: 'TC-61814562'

    include_examples 'advanced xla filter',
                     desc: 'all: xla_score is_not 10',
                     payload_proc: lambda {
                       { all: [{ condition: 'xla_score', operator: 'is_not', type: 'default', value: '10' }] }
                     },
                     expected_proc: lambda {
                       [@average_ticket, @good_ticket, @excellent_ticket, @boundary_seventy, @boundary_hundred]
                     },
                     test_id: 'TC-61814563'

    include_examples 'advanced xla filter',
                     desc: 'all: xla_score is_greater_than_or_equal 70 (inclusive boundary)',
                     payload_proc: lambda {
                       { all: [{ condition: 'xla_score', operator: 'is_greater_than_or_equal', type: 'default', value: '70' }] }
                     },
                     expected_proc: -> { [@excellent_ticket, @boundary_seventy, @boundary_hundred] },
                     test_id: 'TC-61814564, TC-61813295'

    include_examples 'advanced xla filter',
                     desc: 'all: xla_score is_less_than_or_equal 50',
                     payload_proc: lambda {
                       { all: [{ condition: 'xla_score', operator: 'is_less_than_or_equal', type: 'default', value: '50' }] }
                     },
                     expected_proc: -> { [@poor_ticket, @average_ticket] },
                     test_id: 'TC-61814565'

    include_examples 'advanced xla filter',
                     desc: 'all: xla_score is_less_than_or_equal 100 (upper boundary)',
                     payload_proc: lambda {
                       { all: [{ condition: 'xla_score', operator: 'is_less_than_or_equal', type: 'default', value: '100' }] }
                     },
                     expected_proc: -> { @xla_tickets },
                     test_id: 'TC-61813296'

    # xla_score_level individual level coverage
    include_examples 'advanced xla filter',
                     desc: 'all: xla_score_level is_in [excellent]',
                     payload_proc: lambda {
                       { all: [{ condition: 'xla_score_level', operator: 'is_in', type: 'default', value: ['excellent'] }] }
                     },
                     expected_proc: -> { [@excellent_ticket, @boundary_hundred] },
                     test_id: 'TC-61814570'

    include_examples 'advanced xla filter',
                     desc: 'all: xla_score_level is_in [good]',
                     payload_proc: lambda {
                       { all: [{ condition: 'xla_score_level', operator: 'is_in', type: 'default', value: ['good'] }] }
                     },
                     expected_proc: -> { [@good_ticket] },
                     test_id: 'TC-61814571'

    include_examples 'advanced xla filter',
                     desc: 'all: xla_score_level is_in [average]',
                     payload_proc: lambda {
                       { all: [{ condition: 'xla_score_level', operator: 'is_in', type: 'default', value: ['average'] }] }
                     },
                     expected_proc: -> { [@average_ticket, @boundary_seventy] },
                     test_id: 'TC-61814572'

    include_examples 'advanced xla filter',
                     desc: 'all: xla_score_level is_in [poor]',
                     payload_proc: lambda {
                       { all: [{ condition: 'xla_score_level', operator: 'is_in', type: 'default', value: ['poor'] }] }
                     },
                     expected_proc: -> { [@poor_ticket] },
                     test_id: 'TC-61814573'

    # Combined coverage: xla condition intersected with a non-xla condition
    include_examples 'advanced xla filter',
                     desc: 'all: xla_score_level + priority (xla combined with non-xla default filter)',
                     payload_proc: lambda {
                       {
                         all: [
                           { condition: 'xla_score_level', operator: 'is_in', type: 'default', value: ['good'] },
                           { condition: 'priority', operator: 'is_in', type: 'default', value: [@good_ticket.priority.to_s] }
                         ]
                       }
                     },
                     expected_proc: -> { [@good_ticket] },
                     test_id: 'TC-61813294'

    # Combined coverage: xla_score AND xla_score_level in a single advanced
    # payload - locks the interaction of both xla fields through the DB
    # transform + join path.
    include_examples 'advanced xla filter',
                     desc: 'all: xla_score >= 70 AND xla_score_level in [good, excellent]',
                     payload_proc: lambda {
                       {
                         all: [
                           { condition: 'xla_score', operator: 'is_greater_than_or_equal', type: 'default', value: '70' },
                           { condition: 'xla_score_level', operator: 'is_in', type: 'default', value: %w[good excellent] }
                         ]
                       }
                     },
                     expected_proc: -> { [@excellent_ticket, @boundary_hundred] },
                     test_id: 'TC-61813294'
  end

  describe 'combined filter - xla_score_level + priority intersection' do
    it 'intersects xla_score_level with a non-xla condition in the same query_hash', testID: 'TC-61813294' do
      filter = [
        { condition: 'xla_score_level', operator: 'is_in', type: 'default', value: ['good'] },
        { condition: 'priority', operator: 'is_in', type: 'default', value: [@good_ticket.priority.to_s] }
      ]
      stub_search_response([@good_ticket.id])

      do_filter_request(filter, :search)

      expect(response).to have_http_status(:ok)
      expect(returned_ids).to include(@good_ticket.display_id)
      expect(returned_ids).not_to include(@poor_ticket.display_id)
    end
  end

  describe 'POST /api/_/ticket_filters validation' do
    # Build a minimally valid ticket_filters payload and override query_hash
    # per case so the failures come from the xla value validation rather than
    # from unrelated missing attributes.
    def save_filter_payload(query_hash)
      {
        ticket_filter: {
          name: "XLA Spec #{SecureRandom.hex(4)}",
          query_hash: query_hash,
          order_by: ::Ticket::ApiTicketConstants::ORDER_BY.last,
          order_type: ::Ticket::ApiTicketConstants::ORDER_TYPE.first,
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
          workspace_id: Workspace.primary_workspace&.display_id
        }
      }
    end

    it 'rejects a filter with xla_score below 0', testID: 'TC-61813307' do
      payload = save_filter_payload([{ condition: 'xla_score', operator: 'is', type: 'default', value: '-5' }])

      post XLA_TICKET_FILTERS_PATH, params: payload.to_json, headers: admin_headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects a filter with xla_score above 100', testID: 'TC-61813307' do
      payload = save_filter_payload([{ condition: 'xla_score', operator: 'is', type: 'default', value: '150' }])

      post XLA_TICKET_FILTERS_PATH, params: payload.to_json, headers: admin_headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'accepts xla_score boundary values 0 and 100 at the validator layer', testID: 'TC-61813307' do
      # Boundary values 0 and 100 must not raise a range-validation error for
      # xla_score; we tolerate unrelated validation failures from other fields
      # so the test remains focused on Ticket::TicketFilterQueryHashValidation.
      [0, 100].each do |boundary|
        payload = save_filter_payload([{ condition: 'xla_score', operator: 'is', type: 'default', value: boundary.to_s }])
        post XLA_TICKET_FILTERS_PATH, params: payload.to_json, headers: admin_headers
        errors = (parsed_response['errors'] || []).map { |e| e['message'].to_s }
        range_error = errors.find { |m| m.match?(/range.*0.*100|experience|xla_score/i) }
        expect(range_error).to(be_nil, "unexpected xla_score range error for boundary #{boundary}: #{errors.inspect}")
      end
    end

    it 'rejects a non-numeric xla_score', testID: 'TC-61813322' do
      payload = save_filter_payload([{ condition: 'xla_score', operator: 'is', type: 'default', value: '<script>alert(1)</script>' }])

      post XLA_TICKET_FILTERS_PATH, params: payload.to_json, headers: admin_headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects xla_score_level values not in VALID_LEVEL_NAMES', testID: 'TC-61813322' do
      payload = save_filter_payload([{ condition: 'xla_score_level', operator: 'is_in', type: 'default', value: ['INVALID_LEVEL'] }])

      post XLA_TICKET_FILTERS_PATH, params: payload.to_json, headers: admin_headers

      expect(response).to have_http_status(:bad_request)
    end
  end

  describe 'feature flag gating - itsm_ticket_xla_policy? is false' do
    before do
      allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(false)
    end

    it 'omits the xla key from list responses', testID: 'TC-61813337' do
      stub_search_response([@good_ticket.id])

      get XLA_LIST_PATH, params: list_params, headers: admin_headers

      expect(response).to have_http_status(:ok)
      parsed_response['tickets'].each { |t| expect(t).not_to have_key('xla') }
    end

    it 'hides the xla_score column from personalised headers', testID: 'TC-61813337' do
      get XLA_HEADERS_PATH, params: { version: '_' }, headers: admin_headers

      expect(response).to have_http_status(:ok)
      names = parsed_response['headers'].map { |h| h['name'] || h['key'] }
      expect(names).not_to include('xla_score')
    end
  end

  describe 'multi-workspace isolation (IT + business)' do
    # TC-61813330 / TC-61813331 grouped together. Test accounts default to
    # single_workspace_mode=true; we flip the AccountAdditionalSettings flag
    # for this example only so a second workspace can be created and the
    # workspace_id filter exercised end-to-end.
    #
    # Unlike the top-level params[:workspace_id] shortcut, these two legs
    # send workspace_id INSIDE the filter payload, matching the production
    # shape emitted by the UI:
    #   * flat:     {condition: 'workspace_id', operator: 'is_in',
    #                 value: [{id: '<ws>'}], type: 'default'}
    #   * advanced: {all: [{condition: 'workspace_id', ...}, xla conds...]}
    #
    # The controller's get_ws_filter helper reads workspace_id out of
    # data_hash / advanced_data_hash['all'] and pins the filter context to
    # it, so this is the surface we want locked.
    def ws_condition(ws_display_id)
      { condition: 'workspace_id',
        operator: 'is_in',
        type: 'default',
        value: [{ id: ws_display_id.to_s }] }
    end

    it 'filters xla tickets by workspace_id inside query_hash and advanced_query_hash', testID: 'TC-61813330, TC-61813331' do
      account = Account.current
      ads = account.account_additional_settings || account.create_account_additional_settings!(additional_settings: {})
      original_settings = (ads.additional_settings || {}).deep_dup
      settings = original_settings.deep_dup
      settings[:single_workspace_mode] = false
      ads.update!(additional_settings: settings)
      account.clear_account_additional_settings_from_cache

      begin
        primary_ws = Workspace.primary_workspace
        # :hr is the conventional non-IT business-workspace template in the
        # test fixtures (see Workspace::TEMPLATE_TYPE). There is no :business
        # key - valid template keys are :it/:hr/:facilities/:finance/:legal/
        # :all_purpose/:blank_template.
        secondary_ws = account.workspaces.create!(
          name: "Business Spec WS #{SecureRandom.hex(3)}",
          state: Workspace::WORKSPACE_STATE[:active],
          template_type: Workspace::TEMPLATE_TYPE[:hr]
        )
        # Account#workspaces_from_cache_by_display_ids memoises the workspace
        # list on the Account instance and is consulted by the controller
        # to resolve workspace_id filter values into a Workspace. Without
        # clearing it here the newly-created secondary workspace would be
        # invisible and the filter would silently fall back to
        # current_context (primary), returning an empty list for the
        # secondary-workspace leg.
        account.clear_workspaces_from_cache
        # Grant the admin user explicit workspace privileges on BOTH the
        # primary and the secondary workspaces. Flipping the account into
        # multi-workspace mode makes the tickets controller's authorisation
        # checks rely on workspace_privileges rather than role-only access,
        # so the primary privilege must also be materialised here.
        ws_ids = [primary_ws.display_id, secondary_ws.display_id]
        ws_ids.each do |ws_display_id|
          @admin_user.workspace_privileges.find_or_create_by(workspace_id: ws_display_id)
        end
        # User#privileged_workspaces_cache drives several downstream
        # authorisation checks; stub it so both workspaces are visible to
        # this admin user regardless of cache-warming order.
        allow_any_instance_of(User).to receive(:privileged_workspaces_cache).and_return(ws_ids)
        # Helpdesk::Ticket.permissible(user) resolves through
        # Workspace::PermissibleQuery::Tickets which depends on
        # User#privileged_workspaces_groups_by_scope - a query over
        # workspace_privileges + per-workspace roles that would otherwise
        # require seeding a full role/group stack for the secondary
        # workspace. Stub it to grant :all_tickets scope on both workspaces
        # so the controller's permissible filter does not exclude the
        # secondary ticket under test.
        allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope)
          .and_return(all: { ws: ws_ids })

        # Create the secondary-workspace ticket while the secondary
        # workspace is current so all nested associations (ticket_states,
        # statuses, xla_detail) get wired to it rather than primary.
        # Score 88 + level :good is chosen deliberately so that it matches
        # BOTH the flat (level=good) and the advanced (score>=70 AND level
        # in [good, excellent]) filter legs below.
        secondary_ws.make_current
        secondary_ws_ticket = build_xla_ticket(score: 88, level: :good)
        secondary_ws_ticket.update_column(:workspace_id, secondary_ws.display_id)
        primary_ws.make_current

        # ---------------------------------------------------------------
        # Leg 1: flat query_hash with workspace_id + xla_score_level
        # ---------------------------------------------------------------
        # Primary: @good_ticket (score 65, level good) satisfies level=good
        # and lives in primary_ws.
        primary_flat = [
          { condition: 'xla_score_level', operator: 'is_in', type: 'default', value: ['good'] },
          ws_condition(primary_ws.display_id)
        ]
        stub_search_response([@good_ticket.id])
        get XLA_LIST_PATH,
            params: list_params(query_hash: primary_flat.to_json),
            headers: admin_headers
        expect(response).to have_http_status(:ok)
        expect(returned_ids).to include(@good_ticket.display_id)
        expect(returned_ids).not_to include(secondary_ws_ticket.display_id)
        primary_good = ticket_by_id(@good_ticket.display_id)
        expect(primary_good['xla']).to eq('score' => 65, 'score_level' => 'good')

        # Secondary: secondary_ws_ticket (score 88, level good) in secondary_ws.
        secondary_flat = [
          { condition: 'xla_score_level', operator: 'is_in', type: 'default', value: ['good'] },
          ws_condition(secondary_ws.display_id)
        ]
        stub_search_response([secondary_ws_ticket.id])
        get XLA_LIST_PATH,
            params: list_params(query_hash: secondary_flat.to_json),
            headers: admin_headers
        expect(response).to have_http_status(:ok)
        expect(returned_ids).to include(secondary_ws_ticket.display_id)
        expect(returned_ids).not_to include(@good_ticket.display_id)
        secondary_payload = ticket_by_id(secondary_ws_ticket.display_id)
        expect(secondary_payload['xla']).to eq('score' => 88, 'score_level' => 'good')

        # ---------------------------------------------------------------
        # Leg 2: advanced_query_hash with workspace_id + xla_score +
        # xla_score_level all inside `all:`
        # ---------------------------------------------------------------
        # Primary: xla_score >= 70 AND level in [good, excellent] matches
        # @excellent_ticket (95, excellent) and @boundary_hundred (100,
        # excellent); @good_ticket (65, good) is excluded by the score
        # bound.
        primary_advanced = {
          all: [
            ws_condition(primary_ws.display_id),
            { condition: 'xla_score', operator: 'is_greater_than_or_equal', type: 'default', value: '70' },
            { condition: 'xla_score_level', operator: 'is_in', type: 'default', value: %w[good excellent] }
          ]
        }
        stub_search_response([@excellent_ticket.id, @boundary_hundred.id])
        get XLA_LIST_PATH,
            params: list_params(advanced_query_hash: primary_advanced.to_json),
            headers: admin_headers
        expect(response).to have_http_status(:ok)
        primary_adv_ids = returned_ids
        expect(primary_adv_ids).to include(@excellent_ticket.display_id)
        expect(primary_adv_ids).to include(@boundary_hundred.display_id)
        expect(primary_adv_ids).not_to include(@good_ticket.display_id)
        expect(primary_adv_ids).not_to include(secondary_ws_ticket.display_id)

        # Secondary: secondary_ws_ticket (88, good) satisfies score>=70 AND
        # level in [good, excellent] in secondary_ws.
        secondary_advanced = {
          all: [
            ws_condition(secondary_ws.display_id),
            { condition: 'xla_score', operator: 'is_greater_than_or_equal', type: 'default', value: '70' },
            { condition: 'xla_score_level', operator: 'is_in', type: 'default', value: %w[good excellent] }
          ]
        }
        stub_search_response([secondary_ws_ticket.id])
        get XLA_LIST_PATH,
            params: list_params(advanced_query_hash: secondary_advanced.to_json),
            headers: admin_headers
        expect(response).to have_http_status(:ok)
        secondary_adv_ids = returned_ids
        expect(secondary_adv_ids).to include(secondary_ws_ticket.display_id)
        expect(secondary_adv_ids).not_to include(@excellent_ticket.display_id)
        expect(secondary_adv_ids).not_to include(@boundary_hundred.display_id)
        secondary_adv_payload = ticket_by_id(secondary_ws_ticket.display_id)
        expect(secondary_adv_payload['xla']).to eq('score' => 88, 'score_level' => 'good')
      ensure
        ads.update!(additional_settings: original_settings)
        account.clear_account_additional_settings_from_cache
      end
    end
  end
end
