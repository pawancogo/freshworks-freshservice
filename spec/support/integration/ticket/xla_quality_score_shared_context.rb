# frozen_string_literal: true

# Shared helpers for XLA Quality Score request specs.
RSpec.shared_context 'XLA Quality Score integration' do
  include UsersHelper
  include WorkspaceHelper
  include Integration::Core::TicketApiHelper
  include Integration::Core::PolicyApiHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:api_headers) do
    {
      'Content-Type'  => 'application/json',
      'Accept'        => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  # Monday June 1, 2026 — guaranteed weekday, not a seed holiday. We anchor
  # lifecycle events at base_monday + offset for deterministic BH math. All
  # FRT scenarios stay within a single day to avoid the midnight gap of a
  # 12 AM - 11:59 PM "24/7" calendar.
  let(:base_monday) { Time.zone.local(2026, 6, 1) }

  before do
    restore_account_context!
    @account = Account.current
    allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
    cleanup_policies!(policy_type: :xla)
    setup_full_week_calendar!
  end

  after { travel_back }

  # ════════════════════════════════════════════════════════════════════════
  #  Context helpers
  # ════════════════════════════════════════════════════════════════════════

  def restore_account_context!
    make_account_current
    Workspace.primary_workspace&.make_current
  end

  # ──────────────────────────────────────────────────────────────────────
  #  Business calendar setup
  # ──────────────────────────────────────────────────────────────────────
  def setup_full_week_calendar!
    update_default_calendar(working_hours: full_day_hours, full_week: true)
  end

  # 9 AM – 5 PM, Mon–Fri (no weekends). Used by FRT-6 (BH overlap = 0
  # when ticket lifecycle runs entirely on Sunday).
  def setup_weekday_business_hours!
    update_default_calendar(
      working_hours: weekday_hours('9:00 am', '5:00 pm'),
      full_week:     false
    )
  end

  def full_day_hours
    (0..6).index_with { { beginning_of_workday: '12:00 am', end_of_workday: '11:59 pm' } }
  end

  def weekday_hours(start_time, end_time)
    (1..5).index_with { { beginning_of_workday: start_time, end_of_workday: end_time } }
  end

  def update_default_calendar(working_hours:, full_week: false)
    restore_account_context!
    workspace_id = Workspace.current&.display_id || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    weekdays     = full_week ? [0, 1, 2, 3, 4, 5, 6] : [1, 2, 3, 4, 5]
    cal = BusinessCalendar.where(
      account_id:   Account.current.id,
      is_default:   true,
      workspace_id: workspace_id
    ).first
    cal.business_time_data = {
      working_hours: working_hours,
      weekdays:      weekdays,
      fullweek:      full_week
    }
    cal.time_zone = Time.zone.name
    cal.version   = 2
    cal.save!(validate: false)
    cal
  end

  # ──────────────────────────────────────────────────────────────────────
  #  SLA target setup
  # ──────────────────────────────────────────────────────────────────────
  #
  # XLA scoring reads sla_detail.response_time at compute time. The default
  # SLA policy ships with per-priority response_time targets that vary;
  # tests need a deterministic target. `configure_sla_response_time!` uses
  # the admin SLA endpoint (PUT /helpdesk/sla_policies/:id) to align every
  # priority's response_time to the same value — same path the admin UI
  # exercises, no direct DB writes.
  def configure_sla_response_time!(seconds:, by_priority: nil)
    restore_account_context!
    sla_policy = @account.sla_policies.ticket.where(is_default: true).first
    details_payload, select_payload = sla_response_time_form_payloads(
      sla_policy, seconds: seconds, by_priority: by_priority
    )
    submit_ticket_sla_policy_json!(sla_policy, details_payload, select_payload)
    expect(response.status).to be_in([200, 302]),
                               "SLA update failed: #{response.status} - #{response.body}"
    sla_policy.reload
  end

  def sla_response_time_form_payloads(sla_policy, seconds:, by_priority:)
    details_payload = {}
    select_payload  = {}
    sla_details_ordered = sla_policy.sla_details.order(:priority).to_a
    idx = 0
    while idx < sla_details_ordered.size
      detail = sla_details_ordered[idx]
      target = by_priority&.dig(detail.priority) || seconds
      details_payload[idx.to_s] = {
        id:               detail.id,
        name:             detail.name,
        priority:         detail.priority,
        response_time:    target,
        resolution_time:  detail.resolution_time,
        override_bhrs:    detail.override_bhrs
      }
      select_payload[idx.to_s] = { resolution_time: '60', response_time: '60' }
      idx += 1
    end
    [details_payload, select_payload]
  end

  def submit_ticket_sla_policy_json!(sla_policy, details_payload, select_payload)
    form_headers = {
      'Accept'        => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
    Sidekiq::Testing.inline! do
      put "/helpdesk/sla_policies/#{sla_policy.id}.json",
          params: {
            helpdesk_sla_policy: { name: sla_policy.name, description: sla_policy.description.to_s },
            SlaDetails: details_payload,
            select:     select_payload
          },
          headers: form_headers,
          xhr: true
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  Score-rule shorthands
  # ════════════════════════════════════════════════════════════════════════

  # Avg agent response time (in time-units; seconds in entity_metrics).
  def q_reward_avg_response_lt(value, score: 40, unit: 'minutes')
    score_entry(operator: 'lesser_than', field_type: 'avg_agent_response_time',
                value: value, score: score, unit: unit)
  end

  def q_penalty_avg_response_gt(value, score: -40, unit: 'minutes')
    score_entry(operator: 'greater_than', field_type: 'avg_agent_response_time',
                value: value, score: score, unit: unit)
  end

  # FRT (fr_due_by — percentage of SLA response_time target).
  def q_reward_frt_lt(value_pct, score: 40)
    score_entry(operator: 'lesser_than', field_type: 'fr_due_by',
                value: value_pct, score: score)
  end

  def q_penalty_frt_gte(value_pct, score: -40)
    score_entry(operator: 'greater_than_or_equal', field_type: 'fr_due_by',
                value: value_pct, score: score)
  end

  def q_penalty_frt_gt(value_pct, score: -40)
    score_entry(operator: 'greater_than', field_type: 'fr_due_by',
                value: value_pct, score: score)
  end

  # Reopen rate (reopen_count).
  def q_reward_reopen_lt(value, score: 25)
    score_entry(operator: 'lesser_than', field_type: 'reopen_count',
                value: value, score: score)
  end

  def q_reward_reopen_lte(value, score: 25)
    score_entry(operator: 'lesser_than_or_equal', field_type: 'reopen_count',
                value: value, score: score)
  end

  def q_penalty_reopen_gt(value, score: -30)
    score_entry(operator: 'greater_than', field_type: 'reopen_count',
                value: value, score: score)
  end

  def q_penalty_reopen_gte(value, score: -30)
    score_entry(operator: 'greater_than_or_equal', field_type: 'reopen_count',
                value: value, score: score)
  end

  # Reassignment rate (public_reassignment_count).
  def q_reward_reassign_lt(value, score: 25)
    score_entry(operator: 'lesser_than', field_type: 'public_reassignment_count',
                value: value, score: score)
  end

  def q_penalty_reassign_gte(value, score: -30)
    score_entry(operator: 'greater_than_or_equal', field_type: 'public_reassignment_count',
                value: value, score: score)
  end

  def q_penalty_reassign_gt(value, score: -30)
    score_entry(operator: 'greater_than', field_type: 'public_reassignment_count',
                value: value, score: score)
  end

  # Resolution note. Even though semantically boolean, the rule_engine
  # virtual_agent config maps the `resolution_note` field to the numeric
  # handler, and the entity_metrics_builder emits 1 (present) / 0 (absent).
  # So the rule's `value` must be the matching integer for the Numeric
  # handler's `is`/`is_not` operators to fire.
  def q_reward_resolution_note_present(score: 40)
    score_entry(operator: 'is', field_type: 'resolution_note',
                value: true, score: score, unit: 'boolean')
  end

  def q_penalty_resolution_note_absent(score: -40)
    score_entry(operator: 'is', field_type: 'resolution_note',
                value: false, score: score, unit: 'boolean')
  end

  # Schema-only deduction used to satisfy "at least one deduction per
  # positive-weighted theme" validation when a test cares only about
  # rewards. Threshold is so far above any realistic value that the rule
  # never matches, so it doesn't affect scoring.
  def unreachable_deduction_for(metric)
    case metric
    when :avg_agent_response_time
      score_entry(operator: 'greater_than', field_type: 'avg_agent_response_time',
                  value: 1_000, score: -1, unit: 'days')
    when :fr_due_by
      score_entry(operator: 'greater_than', field_type: 'fr_due_by',
                  value: 1_000_000, score: -1)
    when :reopen_rate
      score_entry(operator: 'greater_than', field_type: 'reopen_count',
                  value: 1_000_000, score: -1)
    when :public_reassignment_rate
      score_entry(operator: 'greater_than', field_type: 'public_reassignment_count',
                  value: 1_000_000, score: -1)
    when :resolution_note
      q_penalty_resolution_note_absent(score: -1).merge(value: -1)
    else
      score_entry(operator: 'greater_than', field_type: metric.to_s,
                  value: 1_000_000, score: -1)
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  Policy builders
  # ════════════════════════════════════════════════════════════════════════
  #
  # Build & POST an XLA policy. Condition matches `source is 2` so that
  # priority changes / status flips don't unbind the policy. Themes default
  # to R=0%, Q=100%, E=0% unless overridden (driver 5 uses R=40%, Q=60%).

  def policy_with_quality_rules!(metric:, rewards: [], deductions: nil,
                                 weightages: { reliability: 0, quality: 100, effort: 0 },
                                 reliability: nil)
    deductions ||= []
    deductions = deductions.compact
    # Schema validation requires at least one deduction per positive-weighted
    # theme. When a test only configures rewards, attach an unreachable
    # placeholder so the rule set passes validation without affecting scoring.
    deductions = [unreachable_deduction_for(metric)] if deductions.empty?

    quality_block = quality_theme(metric: metric, rewards: rewards, deductions: deductions)

    action_data = build_xla_action_data(
      weightages: weightages,
      reliability: reliability,
      quality:    quality_block
    )
    create_policy!(
      policy_type: :xla,
      headers: api_headers,
      name: "XLA quality #{SecureRandom.hex(3)}",
      condition_data: conditions_wrapper(
        [condition_rule(name: 'source', value: '2')], match: :all
      ),
      action_data: action_data
    )
  end

  # Build a policy with TWO quality metrics under the same theme (used by
  # Driver 5 — resolution_note + reassignment combined).
  def policy_with_quality_metrics!(quality_metrics:, weightages:)
    quality_block = { quality: quality_metrics }
    action_data = build_xla_action_data(
      weightages: weightages,
      reliability: weightages[:reliability].to_i.positive? ? reliability_theme : nil,
      quality:    quality_block
    )
    create_policy!(
      policy_type: :xla,
      headers: api_headers,
      name: "XLA quality multi #{SecureRandom.hex(3)}",
      condition_data: conditions_wrapper(
        [condition_rule(name: 'source', value: '2')], match: :all
      ),
      action_data: action_data
    )
  end

  # Wrap a metric's rule list (deductions/rewards) into the canonical metric
  # block shape that the action_data builder expects.
  def metric_block(deductions: [], rewards: [])
    { deductions: { any: Array(deductions) }, rewards: { any: Array(rewards) } }
  end

  # ════════════════════════════════════════════════════════════════════════
  #  Ticket lifecycle helpers
  # ════════════════════════════════════════════════════════════════════════

  def add_second_agent!
    restore_account_context!
    add_test_agent(@account, role: @account.roles.account_admin_role.id,
                            test_email: "agent-b-#{SecureRandom.hex(4)}@example.com")
  end

  def create_ticket_with_status!(status:, responder_id: nil, priority: 1)
    restore_account_context!
    Sidekiq::Testing.inline! do
      attrs = {
        subject:      "XLA Q #{SecureRandom.hex(3)}",
        description:  '<p>Integration test ticket</p>',
        priority:     priority,
        status:       status,
        source:       2,
        type:         'Incident',
        email:        "req-#{SecureRandom.hex(3)}@example.com",
        headers:      api_headers
      }
      attrs[:responder_id] = responder_id if responder_id
      create_ticket(**attrs)
    end
    expect(response).to have_http_status(:created),
                        "ticket create failed: #{response.status} - #{response.body}"
    body = JSON.parse(response.body)
    display_id = body.dig('ticket', 'display_id') || body.dig('ticket', 'id')
    Helpdesk::Ticket.find_by(display_id: display_id)
  end

  def create_open_ticket!(responder_id: admin_user.id, priority: 1)
    create_ticket_with_status!(status: 2, responder_id: responder_id, priority: priority)
  end

  def reassign_ticket!(ticket, agent_id)
    restore_account_context!
    Sidekiq::Testing.inline! do
      update_ticket(ticket_id: ticket.display_id, headers: api_headers,
                   responder_id: agent_id)
    end
    expect(response).to have_http_status(:ok),
                        "reassign failed: #{response.status} - #{response.body}"
    ticket.reload
  end

  def update_ticket_priority!(ticket, priority)
    restore_account_context!
    Sidekiq::Testing.inline! do
      update_ticket(ticket_id: ticket.display_id, headers: api_headers, priority: priority)
    end
    expect(response).to have_http_status(:ok),
                        "priority update failed: #{response.status} - #{response.body}"
    ticket.reload
  end

  # +bypass_mandatory+ is a query flag (admin-only) that skips mandatory
  # resolution-note requirements on Resolved/Closed transitions so we can
  # drive lifecycle without stuffing a dummy note on every resolve/close.
  def update_ticket_status!(ticket, status, bypass_mandatory: nil, **extra_attrs)
    restore_account_context!
    Sidekiq::Testing.inline! do
      update_ticket(
        ticket_id: ticket.display_id,
        headers: api_headers,
        status: status,
        bypass_mandatory: bypass_mandatory,
        **extra_attrs
      )
    end
    expect(response).to have_http_status(:ok),
                        "status update failed: #{response.status} - #{response.body}"
    ticket.reload
  end

  def resolve_ticket!(ticket)
    update_ticket_status!(ticket, 4, bypass_mandatory: true)
  end

  def close_ticket!(ticket)
    update_ticket_status!(ticket, 5, bypass_mandatory: true)
  end

  def reopen_ticket!(ticket, status: 2)
    update_ticket_status!(ticket, status)
  end

  # Add resolution note via the public ticket update endpoint. The
  # controller converts `resolution_notes:` to nested
  # resolution_notes_attributes (notes_html), and accepts_nested_attributes_for
  # builds-or-updates the singular resolution_notes record.
  def add_resolution_note!(ticket, html: '<p>Issue fixed</p>')
    restore_account_context!
    Sidekiq::Testing.inline! do
      update_ticket(ticket_id: ticket.display_id, headers: api_headers,
                   resolution_notes: html)
    end
    expect(response).to have_http_status(:ok),
                        "add resolution note failed: #{response.status} - #{response.body}"
    ticket.reload
  end

  # Empty notes_html on the resolution_notes record — equivalent to
  # deletion for the metric (resolution_note evaluates `notes_html.present?`).
  def delete_resolution_note!(ticket)
    add_resolution_note!(ticket, html: '')
  end

  # Drive `reopen_count` to the requested value via repeated resolve →
  # reopen cycles through the admin update API.
  def cycle_reopens!(ticket, count:, reopen_status: 2)
    count.times do
      resolve_ticket!(ticket)
      reopen_ticket!(ticket, status: reopen_status)
    end
    ticket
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

  def fetch_live_score!(ticket)
    restore_account_context!
    get "/api/_/tickets/#{ticket.display_id}/score", headers: api_headers
    expect(response).to have_http_status(:ok),
                        "score fetch failed: #{response.status} - #{response.body}"
    live_score_hash_from_api_body(JSON.parse(response.body))
  end

  def live_score_hash_from_api_body(body)
    {
      reliability: scaled_live_theme_score(body, :reliability),
      quality:     scaled_live_theme_score(body, :quality),
      effort:      scaled_live_theme_score(body, :effort),
      xla:         body['xla_score'].to_i
    }
  end

  def scaled_live_theme_score(body, theme)
    block = body[theme.to_s]
    return nil if block.blank?
    max = block['max_score'].to_i
    return 0 if max.zero?
    (block['score'].to_f * 100 / max).round
  end

  def bound_policy_id(ticket)
    ticket.reload.xla_detail&.xla_policy_id
  end

  # Touch any ticket field via API to force a recompute. Use this after
  # adding/editing conversations or notes so the ticket's after_commit
  # callback fires and `update_xla_score` persists the latest scores.
  def touch_ticket!(ticket, priority: nil)
    update_ticket_priority!(ticket, priority || ticket.priority.to_i)
  end
end
