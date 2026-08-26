# frozen_string_literal: true

# Shared helpers for XLA Effort Score request specs (split files for CI time limits).
# Suite-level names for XlaActionDataNormalizer metric keys (not inside describe — Lint/ConstantDefinitionInBlock).
REPLIES_METRIC = :requester_response_count
FIELDS_METRIC  = :ticket_updates_by_requester
REPLIES_FIELD  = 'requester_response_count'
FIELDS_FIELD   = 'requester_update_frequency'

RSpec.shared_context 'XLA Effort Score integration' do
  include UsersHelper
  include WorkspaceHelper
  include TicketHelper
  include Ticket::TicketFieldsSpecHelper
  include PortalApiHelpers
  include WorkflowsHelper
  include Integration::Core::TicketApiHelper
  include Integration::Core::PolicyApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:account)    { Account.current }
  let(:portal_password) { 'TestPassword123!' }

  let(:portal_headers) do
    { 'Content-Type' => 'application/json', 'Accept' => 'application/json' }
  end

  let(:api_headers) do
    portal_headers.merge('Authorization' => generate_authorization_header(admin_user))
  end

  # Portal + flexifield updates can hit unpermitted-param raises or the wrong
  # tenant without a real account host — mirror ticket_requester_update_count.
  around do |example|
    previous = ActionController::Parameters.action_on_unpermitted_parameters
    ActionController::Parameters.action_on_unpermitted_parameters = nil
    example.run
  ensure
    ActionController::Parameters.action_on_unpermitted_parameters = previous
  end

  before do
    restore_account_context!
    @account = Account.current
    allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
    allow_any_instance_of(Account).to receive(:workflow_feature_enabled?).and_return(true)
    @account.enable_support_v2 unless @account.support_v2_enabled?
    setup_main_portal_workspace_mapping(@account) if @account.esm_multiple_portals_itsm?
    allow_any_instance_of(Support::LoginController).to receive(:verify_authenticity_token).and_return(true)
    allow_any_instance_of(Support::V2::TicketsController).to receive(:verify_authenticity_token).and_return(true)
    allow_any_instance_of(Support::V2::NotesController).to receive(:verify_authenticity_token).and_return(true) if defined?(Support::V2::NotesController)
    cleanup_policies!(policy_type: :xla)
  end

  # ════════════════════════════════════════════════════════════════════════
  #  Context helpers
  # ════════════════════════════════════════════════════════════════════════

  def restore_account_context!
    make_account_current
    Workspace.primary_workspace&.make_current
  end

  def primary_ws_id
    Workspace.primary_workspace_display_id
  end

  # ──────────────────────────────────────────────────────────────────────
  #  Portal user / session helpers
  # ──────────────────────────────────────────────────────────────────────

  # Create a portal-capable requester. add_new_user produces a non-agent
  # `customer?` user, which is what the note-category callback keys on to
  # mark a public reply as a `customer_reply` (→ requester_response_count).
  def create_portal_user!(email_prefix: 'requester', password: portal_password)
    restore_account_context!
    user = add_new_user(
      Account.current,
      email: "#{email_prefix}-#{SecureRandom.hex(4)}@example.com",
      name: "Portal #{email_prefix}",
      active: true
    )
    user.password = password
    user.password_confirmation = password
    user.allow_save = true
    user.save!
    user
  end

  def sign_in_portal_user!(user:, password: portal_password)
    restore_account_context!
    host! Account.current.full_domain
    post '/support/login',
         params:  { user_session: { email: user.email, password: password } },
         headers: { 'Accept' => 'text/html' }
    expect(response).to have_http_status(:found),
                        "portal sign-in failed: #{response.status} - #{response.body}"
  end

  # ──────────────────────────────────────────────────────────────────────
  #  Field exposure on the portal (so requester edits hit
  #  Support::V2::TicketsController#update without permission errors).
  # ──────────────────────────────────────────────────────────────────────

  def ticket_field_by_name(name)
    restore_account_context!
    Helpdesk::TicketField.find_by(
      account_id:   @account.id,
      workspace_id: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, primary_ws_id],
      name:         name.to_s
    )
  end

  def expose_fields_in_portal!(*names)
    restore_account_context!
    names.flatten.compact.each do |n|
      f = ticket_field_by_name(n)
      f&.update!(visible_in_portal: true, editable_in_portal: true)
    end
    refresh_field_caches!
  end

  def refresh_field_caches!
    restore_account_context!
    @account.clear_ticket_fields_from_cache
    @account.clear_all_ticket_custom_fields if @account.respond_to?(:clear_all_ticket_custom_fields)
    Workspace.primary_workspace&.clear_ticket_fields_from_cache
    [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, primary_ws_id].each do |ws_id|
      Cache::Memcache::Workspace.clear_field_caches(
        account_id: @account.id, entity: 'Helpdesk::TicketField', workspace_id: ws_id
      )
    end
  end

  # Same as ticket_requester_update_count_spec: portal PUT needs the field flagged
  # for portal + caches cleared; nested fields resolve through .ticket_field.
  def make_field_portal_visible!(field)
    restore_account_context!
    tf = field.is_a?(Helpdesk::NestedTicketField) ? field.ticket_field : field
    tf&.update_columns(visible_in_portal: true, editable_in_portal: true, required_in_portal: false)
    refresh_field_caches!
    field.reload
  end

  # ════════════════════════════════════════════════════════════════════════
  #  XLA policy builders
  # ════════════════════════════════════════════════════════════════════════
  #
  # Pre-built rule shorthands targeting the two effort metrics. Each entry
  # matches XlaActionDataNormalizer's per-rule shape.

  def reply_rule(operator:, value:, score:)
    score_entry(operator: operator, field_type: REPLIES_FIELD, value: value, score: score)
  end

  def field_rule(operator:, value:, score:)
    score_entry(operator: operator, field_type: FIELDS_FIELD, value: value, score: score)
  end

  # Build effort theme block from optional reply/field rule arrays. Each
  # metric block is only emitted when at least one rule is supplied — the
  # normaliser tolerates a metric being absent. The validator also requires
  # at least one deduction across the theme, so when callers pass only
  # reward rules we plant a far-out neutral deduction that can never fire.
  def effort_theme_block(reply_rules: [], field_rules: [])
    metrics = {}
    if reply_rules.present?
      d, r = partition_by_score(reply_rules)
      metrics[REPLIES_METRIC] = { deductions: { any: d }, rewards: { any: r } }
    end
    if field_rules.present?
      d, r = partition_by_score(field_rules)
      metrics[FIELDS_METRIC] = { deductions: { any: d }, rewards: { any: r } }
    end
    if metrics.empty? || metrics.values.flat_map { |m| m[:deductions][:any] }.empty?
      metrics[FIELDS_METRIC] ||= { deductions: { any: [] }, rewards: { any: [] } }
      metrics[FIELDS_METRIC][:deductions][:any] <<
        field_rule(operator: 'greater_than', value: 999_999, score: -1)
    end
    { effort: metrics }
  end

  def partition_by_score(rules)
    rules.partition { |r| r[:score].to_i.negative? }
  end

  # Reliability / quality structural deductions — required by the policy
  # validators when the corresponding theme weight is positive.
  def reliability_block_for_weighted
    {
      reliability: {
        due_by: {
          deductions: { any: [score_entry(operator: 'greater_than',
                                          field_type: 'resolution_time_bhrs',
                                          value: 999_999, score: -1)] },
          rewards: { any: [] }
        }
      }
    }
  end

  def quality_block_for_weighted
    {
      quality: {
        public_reassignment_rate: {
          deductions: { any: [score_entry(operator: 'greater_than_or_equal',
                                          field_type: 'public_reassignment_count',
                                          value: 999_999, score: -1)] },
          rewards: { any: [] }
        }
      }
    }
  end

  # Effort-only policy builder. By default policy keys off the ticket
  # `source` (=2 for our test tickets) so the policy stays bound even when
  # a test mutates priority/status mid-flow.
  def effort_only_policy!(reply_rules: [], field_rules: [], weightages: { reliability: 0, quality: 0, effort: 100 })
    themes = []
    themes << reliability_block_for_weighted if weightages[:reliability].to_i.positive?
    themes << quality_block_for_weighted     if weightages[:quality].to_i.positive?
    themes << effort_theme_block(reply_rules: reply_rules, field_rules: field_rules)

    action_data = {
      theme_weightages: weightages,
      conditions:       { all: themes }
    }
    create_policy!(
      policy_type:    :xla,
      headers:        api_headers,
      name:           "Effort #{SecureRandom.hex(3)}",
      condition_data: conditions_wrapper(
        [condition_rule(name: 'source', value: '2')], match: :all
      ),
      action_data:    action_data
    )
  end

  # ════════════════════════════════════════════════════════════════════════
  #  Ticket / activity helpers
  # ════════════════════════════════════════════════════════════════════════

  def create_test_ticket!(requester:, **attrs)
    restore_account_context!
    ticket_params = effort_ticket_create_params(requester: requester, **attrs)
    create_ticket(**ticket_params)
    assert_ticket_created_response!
    Helpdesk::Ticket.find_by(display_id: ticket_display_id_from_response)
  end

  def effort_ticket_create_params(requester:, **attrs)
    {
      subject:      "Effort #{SecureRandom.hex(3)}",
      description:  '<p>integration test</p>',
      priority:     attrs[:priority] || 2,
      status:       attrs[:status]   || 2,
      source:       attrs[:source]   || 2,
      type:         attrs[:type]     || 'Incident',
      requester_id: requester.id,
      responder_id: attrs[:responder_id],
      headers:      api_headers,
      **attrs.except(:priority, :status, :source, :type, :responder_id)
    }
  end

  def assert_ticket_created_response!
    expect(response).to have_http_status(:created),
                        "ticket create failed: #{response.status} - #{response.body}"
  end

  def ticket_display_id_from_response
    body = JSON.parse(response.body)
    body.dig('ticket', 'display_id') || body.dig('ticket', 'id')
  end

  def portal_field_update!(ticket, payload)
    restore_account_context!
    host! Account.current.full_domain
    Sidekiq::Testing.inline! do
      put "/support/v2/tickets/#{ticket.display_id}.json",
          params:  { helpdesk_ticket: payload }.to_json,
          headers: portal_headers
    end
    expect(response.status).to eq(200),
                               "portal update failed: #{response.status} - #{response.body}"
    ticket.reload
  end

  def portal_reply!(ticket, body: 'requester reply')
    restore_account_context!
    host! Account.current.full_domain
    Sidekiq::Testing.inline! do
      post "/support/v2/tickets/#{ticket.display_id}/notes",
           params:  { helpdesk_note: { note_body_attributes: { body_html: "<p>#{body}</p>" } } }.to_json,
           headers: portal_headers
    end
    expect(response.status).to be_in([200, 201]),
                                "portal reply failed: #{response.status} - #{response.body}"
    ticket.reload
  end

  def agent_public_reply!(ticket, body: 'agent reply', agent_user: admin_user)
    Sidekiq::Testing.inline! do
      create_ticket_note(
        ticket_id: ticket.display_id,
        body:      { body: body, private: false },
        headers:   portal_headers.merge('Authorization' => generate_authorization_header(agent_user))
      )
    end
    expect(response).to have_http_status(:created)
    ticket.reload
  end

  def agent_private_note!(ticket, body: 'agent private')
    Sidekiq::Testing.inline! do
      create_ticket_note(
        ticket_id: ticket.display_id,
        body:      { body: body, private: true },
        headers:   api_headers
      )
    end
    expect(response).to have_http_status(:created)
    ticket.reload
  end

  def agent_field_update!(ticket, **attrs)
    # Match xla_quality_score_spec: portal/session flows can leave
    # Account.current / workspace context stale for agent API calls.
    restore_account_context!
    Sidekiq::Testing.inline! do
      update_ticket(ticket_id: ticket.display_id, headers: api_headers, **attrs)
    end
    expect(response).to have_http_status(:ok),
                        "agent update failed: #{response.status} - #{response.body}"
    ticket.reload
  end

  def resolve_ticket!(ticket)
    agent_field_update!(
      ticket,
      status: ::Ticket::TicketField::TicketStatus::RESOLVED,
      bypass_mandatory: true
    )
  end

  def reopen_ticket!(ticket)
    agent_field_update!(ticket, status: ::Ticket::TicketField::TicketStatus::OPEN)
  end

  def close_ticket!(ticket)
    agent_field_update!(
      ticket,
      status: ::Ticket::TicketField::TicketStatus::CLOSED,
      bypass_mandatory: true
    )
  end

  # ════════════════════════════════════════════════════════════════════════
  #  Score readers
  # ════════════════════════════════════════════════════════════════════════

  # Returns { effort:, xla: } for an open ticket via the live API.
  # For E=100% policies (the default in this suite), effort.score == raw
  # because LiveScoreService scales by weight/100.
  def fetch_live_score!(ticket)
    restore_account_context!
    get "/api/_/tickets/#{ticket.display_id}/score", headers: api_headers
    expect(response).to have_http_status(:ok),
                        "score fetch failed: #{response.status} - #{response.body}"
    live_score_payload_from_body(JSON.parse(response.body))
  end

  def live_score_payload_from_body(body)
    {
      reliability: scaled_theme_score(body, :reliability),
      quality:     scaled_theme_score(body, :quality),
      effort:      scaled_theme_score(body, :effort),
      xla:         body['xla_score'].to_i
    }
  end

  def scaled_theme_score(body, theme)
    block = body[theme.to_s]
    return nil if block.blank?
    max = block['max_score'].to_i
    return 0 if max.zero?
    (block['score'].to_f * 100 / max).round
  end

  def persisted_scores(ticket)
    detail = ticket.reload.xla_detail
    {
      reliability: detail&.reliability_score,
      quality:     detail&.quality_score,
      effort:      detail&.effort_score,
      xla:         detail&.xla_score
    }
  end

  def reload_counts(ticket)
    restore_account_context!
    t = Helpdesk::Ticket.find_by(display_id: ticket.display_id)
    hash = t.schema_less_ticket&.reports_hash || {}
    {
      replies: hash['customer_reply_count'].to_i,
      fields:  hash['requester_update_count'].to_i
    }
  end

  def bound_policy_id(ticket)
    restore_account_context!
    ticket.reload.xla_detail&.xla_policy_id
  end

  # ════════════════════════════════════════════════════════════════════════
  #  Field exposure shorthand for the most-used standard fields
  # ════════════════════════════════════════════════════════════════════════
  def expose_common_portal_fields!
    expose_fields_in_portal!(:status, :priority, :urgency, :impact, :group, :department, :agent)
  end

  # Drive a requester field update via the portal session. Picks priority
  # field by default — already exposed by `expose_common_portal_fields!`.
  def requester_priority_step!(ticket, value)
    portal_field_update!(ticket, { priority: value })
  end

  # Build a fresh ticket fully wired up for a single test:
  #   - portal-exposed common fields
  #   - signed-in requester portal session
  #   - bound XLA policy (verified)
  def fresh_test_ticket!(reply_rules: [], field_rules: [], priority: 2,
                         weightages: { reliability: 0, quality: 0, effort: 100 })
    expose_common_portal_fields!
    effort_only_policy!(reply_rules: reply_rules, field_rules: field_rules, weightages: weightages)
    requester = create_portal_user!
    sign_in_portal_user!(user: requester)
    ticket = create_test_ticket!(requester: requester, priority: priority)
    expect(bound_policy_id(ticket)).to be_present, 'XLA policy did not bind on create'
    [ticket, requester]
  end

  # ──────────────────────────────────────────────────────────────────────
  #  Default rule shorthands matching the spec's "shared defaults"
  # ──────────────────────────────────────────────────────────────────────
  def default_reply_rules
    [
      reply_rule(operator: 'greater_than_or_equal', value: 2, score: -30),
      reply_rule(operator: 'lesser_than',           value: 2, score: 25)
    ]
  end

  def default_field_rules
    [
      field_rule(operator: 'greater_than_or_equal', value: 3, score: -30),
      field_rule(operator: 'lesser_than',           value: 3, score: 25)
    ]
  end
end
