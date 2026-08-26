# frozen_string_literal: true

# TC-61811624 (file ticket_xla_policy_escalation_4_spec.rb): SLA resolution 15 min (900s) + XLA due_by on
# resolution_time_bhrs (% of SLA consumed). Advance 9s (~1% of 900s); live score API vs persisted xla_detail.

require_relative 'ticket_xla_policy_escalation_spec_shared'
require_relative 'ticket_xla_policy_escalation_manual_shared_context'

RSpec.describe 'Ticket XLA reliability live score vs persisted (SLA + due_by)', type: :request do
  include ActiveSupport::Testing::TimeHelpers
  include_context 'ticket XLA policy escalation integration base'
  include_context 'ticket XLA manual breach example helpers'

  let(:sla_resolution_seconds) { 900 } # 15 minutes
  let(:score_anchor_time) { Time.zone.local(2026, 6, 2, 10, 0, 0) }

  def setup_full_week_calendar!
    workspace_id = Workspace.current&.display_id || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    cal = BusinessCalendar.where(
      account_id: Account.current.id,
      is_default: true,
      workspace_id: workspace_id
    ).first
    raise 'expected default BusinessCalendar for workspace' unless cal
    cal.business_time_data = {
      working_hours: (0..6).index_with { { beginning_of_workday: '12:00 am', end_of_workday: '11:59 pm' } },
      weekdays: [0, 1, 2, 3, 4, 5, 6],
      fullweek: true
    }
    cal.time_zone = Time.zone.name
    cal.version = 2
    cal.save!(validate: false)
    cal
  end

  def sla_policy_update_payloads(sla_policy, seconds)
    details_payload = {}
    select_payload = {}
    ordered = sla_policy.sla_details.order(:priority).to_a
    idx = 0
    while idx < ordered.size
      detail = ordered[idx]
      key = idx.to_s
      details_payload[key] = {
        id: detail.id,
        name: detail.name,
        priority: detail.priority,
        response_time: detail.response_time,
        resolution_time: seconds,
        override_bhrs: detail.override_bhrs
      }
      select_payload[key] = { resolution_time: '60', response_time: '60' }
      idx += 1
    end
    [details_payload, select_payload]
  end

  def put_ticket_sla_policy_resolution!(sla_policy, details_payload, select_payload)
    auth = generate_authorization_header(integration_admin_user)
    put "/helpdesk/sla_policies/#{sla_policy.id}.json",
        params: {
          helpdesk_sla_policy: {
            name: sla_policy.name,
            description: sla_policy.description.to_s
          },
          SlaDetails: details_payload,
          select: select_payload
        },
        headers: { 'Accept' => 'application/json', 'Authorization' => auth },
        xhr: true
    xla_escalation_drain_sidekiq!
  end

  def expect_all_sla_details_resolution_time!(sla_policy, seconds)
    sla_policy.reload.sla_details.each do |d|
      expect(d.resolution_time.to_i).to eq(seconds)
    end
  end

  def configure_sla_resolution_target!(seconds:)
    sla_policy = @integration_account.sla_policies.ticket.find_by(is_default: true)
    raise 'expected default ticket SLA policy' unless sla_policy
    details_payload, select_payload = sla_policy_update_payloads(sla_policy, seconds)
    put_ticket_sla_policy_resolution!(sla_policy, details_payload, select_payload)
    expect(response.status).to be_in([200, 302]),
                               "SLA update failed: #{response.status} #{response.body}"
    expect_all_sla_details_resolution_time!(sla_policy, seconds)
  end

  def fetch_live_xla_score!(display_id)
    get "/api/_/tickets/#{display_id}/score", headers: api_headers
    expect(response).to have_http_status(:ok),
                        "score failed: #{response.status} #{response.body}"
    xla_escalation_drain_sidekiq!
    JSON.parse(response.body)['xla_score'].to_i
  end

  def build_tc_61811624_action_data
    # Penalty once any SLA consumption is measurable (% > 0) so ~1% (9s of 900s) applies −30 → live 70.
    deductions = [
      {
        operator: 'greater_than',
        field_type: 'resolution_time_bhrs',
        evaluate_on: 'ticket',
        value: 0,
        score: -30
      }
    ]
    build_action_data(
      reliability: 100,
      quality: 0,
      effort: 0,
      themes: [
        reliability_theme(
          due_by_rule(deductions: deductions, rewards: [])
        )
      ]
    )
  end

  it 'TC-61811624 live score reflects SLA elapsed time before persist; breach after ticket update',
     testID: 'TC-61811624' do
    begin
      @integration_account.make_current
      Workspace.primary_workspace&.make_current
      host! @integration_account.full_domain

      setup_full_week_calendar!
      configure_sla_resolution_target!(seconds: sla_resolution_seconds)
      # Request cycle clears Account.current; Workspace.primary_workspace needs it for workspace_display_id.
      @integration_account.make_current
      Workspace.primary_workspace&.make_current

      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811624 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_tc_61811624_action_data,
          escalations: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
        ).merge(workspace_id: workspace_display_id)
      )

      xla_mails = []
      allow(SlaNotifier).to receive(:send_email).and_wrap_original do |m, ticket, users, ntype, extra|
        xla_mails << ntype if ntype == EmailNotification::TICKET_XLA_SCORE_BREACHED
        m.call(ticket, users, ntype, extra)
      end

      travel_to score_anchor_time
      ticket_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61811624 #{SecureRandom.hex(4)}",
        description: 'Testing',
        email: agent.email,
        status: 2,
        source: 2,
        type: 'Incident',
        workspace_id: workspace_display_id,
        priority: 1
      )
      public_id = ticket_row['id'] || ticket_row['display_id']
      t = integration_ticket_for_display_id(public_id)

      expect(ticket_xla_score(t)).to eq(100)
      expect(xla_mails).to be_empty

      # 1% of 900s SLA ≈ 9s elapsed (24/7 BH calendar ≈ wall clock).
      travel 9.seconds

      live = fetch_live_xla_score!(public_id)
      expect(live).to eq(70)
      expect(xla_mails).to be_empty

      t.reload
      expect(t.xla_detail.xla_score.to_i).to eq(100)

      manual_close_reopen!(public_id)

      expect(ticket_xla_score(t)).to eq(70)
      expect(xla_mails).to eq([EmailNotification::TICKET_XLA_SCORE_BREACHED])
    ensure
      travel_back
    end
  end
end
