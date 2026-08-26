# frozen_string_literal: true

# Shared helpers for XLA Reliability Score request specs.
RSpec.shared_context 'XLA Reliability Score integration' do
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

  # Monday June 1, 2026 — guaranteed weekday, not a seed holiday. We
  # anchor lifecycle events at base_monday + offset for deterministic BH
  # math. All scenarios stay within a single day (8 AM – 8 PM window) to
  # avoid the midnight gap of a 12 AM - 11:59 PM "24/7" calendar.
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

  def primary_ws_id
    Workspace.primary_workspace_display_id
  end

  # ──────────────────────────────────────────────────────────────────────
  #  Business calendar setup
  # ──────────────────────────────────────────────────────────────────────
  #
  # A 7-day, 12 AM – 11:59 PM calendar makes `business_time_until` ≈
  # wall-clock seconds for any interval contained in a single day. We use
  # this to drive `change_resolution_time_by_bhrs` through real callbacks
  # while keeping the math deterministic.
  def setup_full_week_calendar!
    update_default_calendar(
      working_hours: full_day_hours,
      full_week:     true
    )
  end

  # 9 AM – 5 PM, Mon–Fri (no weekends). Used by case 9 (BH overlap = 0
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
  # The default account ships with a ticket SLA policy whose details vary
  # per priority. Tests here need a known resolution_time independent of
  # priority (because some cases change priority mid-lifecycle without
  # wanting to flip the target). `configure_sla_target!` aligns every
  # priority's resolution_time to a single value by hitting the SLA
  # admin endpoint — `PUT /helpdesk/sla_policies/:id` — which is the
  # same path the admin UI uses. No direct DB writes.
  def configure_sla_target!(seconds:)
    restore_account_context!
    sla_policy = @account.sla_policies.ticket.where(is_default: true).first
    details_payload, select_payload = sla_resolution_target_form_payloads(sla_policy, seconds: seconds)
    submit_reliability_sla_policy_json!(sla_policy, details_payload, select_payload)
    expect(response.status).to be_in([200, 302]),
                               "SLA update failed: #{response.status} - #{response.body}"
    assert_all_sla_detail_resolution_times!(sla_policy, seconds)
    sla_policy
  end

  def sla_resolution_target_form_payloads(sla_policy, seconds:)
    details_payload = {}
    select_payload = {}
    sla_details_ordered = sla_policy.sla_details.order(:priority).to_a
    idx = 0
    while idx < sla_details_ordered.size
      detail = sla_details_ordered[idx]
      details_payload[idx.to_s] = {
        id:               detail.id,
        name:             detail.name,
        priority:         detail.priority,
        response_time:    detail.response_time,
        resolution_time:  seconds,
        override_bhrs:    detail.override_bhrs
      }
      select_payload[idx.to_s] = {
        resolution_time: '60',
        response_time:   '60'
      }
      idx += 1
    end
    [details_payload, select_payload]
  end

  def submit_reliability_sla_policy_json!(sla_policy, details_payload, select_payload)
    form_headers = {
      'Accept'        => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
    Sidekiq::Testing.inline! do
      put "/helpdesk/sla_policies/#{sla_policy.id}.json",
          params: {
            helpdesk_sla_policy: {
              name:        sla_policy.name,
              description: sla_policy.description.to_s
            },
            SlaDetails: details_payload,
            select:     select_payload
          },
          headers: form_headers,
          xhr: true
    end
  end

  def assert_all_sla_detail_resolution_times!(sla_policy, seconds)
    sla_policy.reload
    sla_policy.sla_details.each do |detail|
      expect(detail.resolution_time.to_i).to eq(seconds.to_i),
                                              "SLA target not applied for priority=#{detail.priority}"
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  Score-rule shorthands (canonical XLA rule entries)
  # ════════════════════════════════════════════════════════════════════════
  #
  # Reliability rule shorthands keyed off `resolution_time_bhrs` (a
  # percentage of SLA target). All evaluate on `ticket`. Keep these focused
  # on the thresholds the spec actually tests; tier ordering is handled by
  # XlaActionDataNormalizer.

  def r_reward_lt(value, score: 10)
    score_entry(operator: 'lesser_than', field_type: 'resolution_time_bhrs',
                value: value, score: score)
  end

  def r_reward_lte(value, score: 10)
    score_entry(operator: 'lesser_than_or_equal', field_type: 'resolution_time_bhrs',
                value: value, score: score)
  end

  def r_penalty_gt(value, score: -20)
    score_entry(operator: 'greater_than', field_type: 'resolution_time_bhrs',
                value: value, score: score)
  end

  def r_penalty_gte(value, score: -20)
    score_entry(operator: 'greater_than_or_equal', field_type: 'resolution_time_bhrs',
                value: value, score: score)
  end

  # Quality penalty when public reassignment count >= 1.
  def q_penalty_reassignment_gte(value = 1, score: -20)
    score_entry(operator: 'greater_than_or_equal', field_type: 'public_reassignment_count',
                value: value, score: score)
  end

  # ════════════════════════════════════════════════════════════════════════
  #  Policy / ticket / lifecycle / score helpers
  # ════════════════════════════════════════════════════════════════════════

  # Build & POST an XLA policy. The condition matches `source is 2` so
  # that priority changes mid-lifecycle do NOT unbind the policy (cases
  # 13/14). Both themes always carry at least one deduction (structural
  # validations require it for any positive-weight theme).
  def policy_with_rules!(reliability_rewards: [], reliability_deductions: nil,
                         quality_rewards: [], quality_deductions: nil,
                         weightages: { reliability: 60, quality: 40, effort: 0 })
    reliability_deductions ||= [r_penalty_gt(10_000)]
    quality_deductions     ||= [q_penalty_reassignment_gte(1)]

    action_data = build_xla_action_data(
      weightages: weightages,
      reliability: reliability_theme(rewards: reliability_rewards,
                                     deductions: reliability_deductions),
      quality: quality_theme(metric: :public_reassignment_rate,
                             rewards: quality_rewards,
                             deductions: quality_deductions)
    )
    create_policy!(
      policy_type: :xla,
      headers: api_headers,
      name: "XLA reliability #{SecureRandom.hex(3)}",
      condition_data: conditions_wrapper(
        [condition_rule(name: 'source', value: '2')], match: :all
      ),
      action_data: action_data
    )
  end

  # Spin up a fresh agent. Uses the existing account_admin role so the
  # agent can be assigned as a responder without privilege guards firing.
  def add_second_agent!
    restore_account_context!
    add_test_agent(@account, role: @account.roles.account_admin_role.id,
                            test_email: "agent-b-#{SecureRandom.hex(4)}@example.com")
  end

  # Create a ticket via API. The default `source: 2` matches our policy
  # condition (`source is 2`); priority defaults to 1 but can be flipped
  # per-test (case 13/14) without unbinding because the condition keys on
  # source rather than priority.
  def create_open_ticket!(responder_id:, **attrs)
    restore_account_context!
    params = open_ticket_api_params(responder_id: responder_id, **attrs)
    Sidekiq::Testing.inline! { create_ticket(**params) }
    expect(response).to have_http_status(:created),
                        "ticket create failed: #{response.status} - #{response.body}"
    Helpdesk::Ticket.find_by(display_id: open_ticket_display_id_from_response)
  end

  def open_ticket_api_params(responder_id:, **attrs)
    {
      subject:      "XLA #{SecureRandom.hex(3)}",
      description:  '<p>Integration test ticket</p>',
      priority:     attrs[:priority] || 1,
      status:       attrs[:status] || 2,
      source:       attrs[:source] || 2,
      type:         attrs[:type] || 'Incident',
      email:        attrs[:email] || "req-#{SecureRandom.hex(3)}@example.com",
      responder_id: responder_id,
      headers:      api_headers,
      **attrs.except(:priority, :status, :source, :type, :email)
    }
  end

  def open_ticket_display_id_from_response
    body = JSON.parse(response.body)
    body.dig('ticket', 'display_id') || body.dig('ticket', 'id')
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

  def resolve_ticket!(ticket)
    restore_account_context!
    Sidekiq::Testing.inline! do
      update_ticket(
        ticket_id: ticket.display_id,
        headers: api_headers,
        status: 4,
        bypass_mandatory: true
      )
    end
    expect(response).to have_http_status(:ok),
                        "resolve failed: #{response.status} - #{response.body}"
    ticket.reload
  end

  def reopen_ticket!(ticket)
    restore_account_context!
    Sidekiq::Testing.inline! do
      update_ticket(ticket_id: ticket.display_id, headers: api_headers, status: 2)
    end
    expect(response).to have_http_status(:ok),
                        "reopen failed: #{response.status} - #{response.body}"
    ticket.reload
  end

  # Persisted XLA scores read after a save+commit cycle (resolve or reassign).
  def persisted_scores(ticket)
    detail = ticket.reload.xla_detail
    {
      reliability: detail&.reliability_score,
      quality:     detail&.quality_score,
      effort:      detail&.effort_score,
      xla:         detail&.xla_score
    }
  end

  # Live-compute scores via /api/_/tickets/:id/score (only meaningful on
  # an OPEN ticket; resolved tickets fall back to persisted values).
  #
  # The blueprint exposes themes as weighted contributions
  # (`{ score: scaled, max_score: weight, ... }`). To get the raw 0..100
  # theme score we unscale by `score * 100 / max_score`. The composite
  # `xla_score` is already on the 0..100 scale.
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

  # ──────────────────────────────────────────────────────────────────────
  #  Lifecycle composer
  # ──────────────────────────────────────────────────────────────────────
  #
  # Most cases share the same shape:
  #   travel_to T0 → create → travel a small bit → reassign → travel to
  #   the band-anchored point → resolve.
  #
  # `worked_seconds` here is the total business-hour seconds we want
  # accumulated by resolve. With a 24/7 calendar, that equals the
  # wall-clock interval (T0 → T_resolve).
  def run_create_reassign_resolve!(target_seconds:, percentage:, anchor_time: nil,
                                   priority: 1)
    anchor_time ||= base_monday.change(hour: 10, min: 0, sec: 0)
    travel_to anchor_time
    configure_sla_target!(seconds: target_seconds)

    agent_b = add_second_agent!
    ticket  = create_open_ticket!(responder_id: admin_user.id, priority: priority)
    expect(bound_policy_id(ticket)).to be_present, 'XLA policy did not bind on create'

    # Reassign 30s after create. This bumps `agent_reassigned_count` to 1
    # and flushes the 30s into `resolution_time_by_bhrs` via callback.
    travel_to anchor_time + 30.seconds
    reassign_ticket!(ticket, agent_b.id)

    # Travel forward so the cumulative wall-clock interval from create to
    # resolve equals (target * percentage / 100). Worked time at resolve
    # then == the requested percentage of the SLA target.
    target_offset_seconds = (target_seconds * percentage / 100.0).round
    travel_to anchor_time + target_offset_seconds.seconds
    resolve_ticket!(ticket)

    ticket
  end
end
