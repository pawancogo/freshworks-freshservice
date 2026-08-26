# frozen_string_literal: true

# XLA Quality Score — Drivers 1–2 (avg time to respond + FRT).

require_relative '../../integration_spec_helper'

RSpec.describe 'XLA Quality Score — Avg respond + FRT', type: :request do
  include_context 'XLA Quality Score integration'

  # ════════════════════════════════════════════════════════════════════════
  #  DRIVER 1 — Average Time to Respond
  # ════════════════════════════════════════════════════════════════════════

  describe 'Avg time to respond' do
    it 'TC-61816007: no conversations exist → metric N/A → Q stays at 100',
       testID: 'TC-61816007' do
      policy_with_quality_rules!(
        metric: :avg_agent_response_time,
        rewards:    [q_reward_avg_response_lt(10, score: 40, unit: 'minutes')],
        deductions: [q_penalty_avg_response_gt(10, score: -40, unit: 'minutes')]
      )

      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      ticket = create_open_ticket!(responder_id: admin_user.id)
      expect(bound_policy_id(ticket)).to be_present, 'XLA policy did not bind on create'

      # 11 minutes pass with NO replies — metric stays nil.
      travel_to base_monday.change(hour: 10, min: 11, sec: 0)
      update_ticket_priority!(ticket, 2) # touch to trigger recompute

      # avg_agent_response_time is nil → neither rule fires → Q = 100.
      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(100)
      expect(scores[:xla]).to     eq(100)
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  DRIVER 2 — First Reply Time (FRT)
  # ════════════════════════════════════════════════════════════════════════
  #
  # `fr_due_by` is `first_response_bhrs_consumed / sla_detail.response_time`
  # × 100. With a 24/7 calendar, business-hour seconds equal wall-clock
  # seconds. `first_response_bhrs_consumed` defers to the persisted
  # `first_resp_time_by_bhrs` once an agent reply lands; otherwise it
  # measures live BH from created_at to now.
  #
  # SLA First Response Time is set per-test via `configure_sla_response_time!`.

  describe 'First reply time (fr_due_by)' do
    let(:frt_t0) { base_monday.change(hour: 10, min: 0, sec: 0) }

    def add_agent_public_note!(ticket, body_text: 'Agent first reply')
      restore_account_context!
      Sidekiq::Testing.inline! do
        create_ticket_note(
          ticket_id: ticket.display_id,
          body: { body: body_text, private: false },
          headers: api_headers
        )
      end
      expect(response).to have_http_status(:created),
                          "note create failed: #{response.status} - #{response.body}"
      ticket.reload
    end

    it 'TC-61816034: never replied past 1.5× SLA → penalty fires',
       testID: 'TC-61816034' do
      policy_with_quality_rules!(
        metric: :fr_due_by,
        rewards:    [q_reward_frt_lt(50, score: 40)],
        deductions: [q_penalty_frt_gte(150, score: -40)]
      )

      travel_to frt_t0
      configure_sla_response_time!(seconds: 900) # 15 min SLA FRT

      ticket = create_open_ticket!(responder_id: admin_user.id)
      expect(bound_policy_id(ticket)).to be_present

      # 23 min later — fr_due_by ≈ 153% (>= 150 penalty fires). No agent
      # reply means the live computation walks BH from created_at → now.
      travel_to frt_t0 + 23.minutes
      update_ticket_priority!(ticket, 2)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(60)
      expect(scores[:xla]).to     eq(60)
    end

    it 'TC-61816035: agent replies at exactly 1.5× SLA boundary → penalty (inclusive)',
       testID: 'TC-61816035' do
      policy_with_quality_rules!(
        metric: :fr_due_by,
        rewards:    [q_reward_frt_lt(50, score: 40)],
        deductions: [q_penalty_frt_gte(150, score: -40)]
      )

      travel_to frt_t0
      configure_sla_response_time!(seconds: 900)

      ticket = create_open_ticket!(responder_id: admin_user.id)

      travel_to frt_t0 + 22.minutes + 30.seconds
      add_agent_public_note!(ticket)
      touch_ticket!(ticket, priority: 2)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(60)
      expect(scores[:xla]).to     eq(60)
    end

    it 'TC-61816036: agent replies within 0.5× SLA → reward fires (clamped 100)',
       testID: 'TC-61816036' do
      policy_with_quality_rules!(
        metric: :fr_due_by,
        rewards:    [q_reward_frt_lt(50, score: 40)],
        deductions: [q_penalty_frt_gte(150, score: -40)]
      )

      travel_to frt_t0
      configure_sla_response_time!(seconds: 900)

      ticket = create_open_ticket!(responder_id: admin_user.id)

      # 7 min ≈ 46.7% → < 50 reward fires.
      travel_to frt_t0 + 7.minutes
      add_agent_public_note!(ticket)
      touch_ticket!(ticket, priority: 2)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(100)
      expect(scores[:xla]).to     eq(100)
    end

    it 'TC-61816038: SLA target switches mid-lifecycle → penalty flips to reward',
       testID: 'TC-61816038' do
      policy_with_quality_rules!(
        metric: :fr_due_by,
        rewards:    [q_reward_frt_lt(50, score: 60)],
        deductions: [q_penalty_frt_gte(150, score: -40)]
      )

      travel_to frt_t0
      # Per-priority SLA: Urgent (4) = 15 min, Low (1) = 60 min.
      configure_sla_response_time!(
        seconds: 900,
        by_priority: { 4 => 900, 1 => 3600 }
      )

      ticket = create_open_ticket!(responder_id: admin_user.id, priority: 4)

      # Agent replies at 22.5 min — under SLA1 (15 min) this is 150% (penalty).
      travel_to frt_t0 + 22.minutes + 30.seconds
      add_agent_public_note!(ticket)
      touch_ticket!(ticket, priority: 4)

      step1 = persisted_scores(ticket)
      expect(step1[:quality]).to eq(60), 'pre-flip: penalty must fire under SLA1'
      expect(step1[:xla]).to     eq(60)

      # Flip to priority 1 (SLA2 = 60 min). 22.5 / 60 = 37.5% → reward.
      update_ticket_priority!(ticket, 1)

      step2 = persisted_scores(ticket)
      expect(step2[:quality]).to eq(100)
      expect(step2[:xla]).to     eq(100)
    end

    it 'TC-61816039: agent replies outside business hours (0 BH elapsed) → reward fires',
       testID: 'TC-61816039' do
      # Switch to 9-5 weekday calendar; lifecycle anchored on Sunday means
      # BH elapsed = 0 across the entire interval → 0% → reward fires.
      setup_weekday_business_hours!

      policy_with_quality_rules!(
        metric: :fr_due_by,
        rewards:    [q_reward_frt_lt(50, score: 40)],
        deductions: [q_penalty_frt_gte(150, score: -40)]
      )

      sunday = base_monday - 1.day # 2026-05-31 (Sunday)
      travel_to sunday.change(hour: 17, min: 30, sec: 0)
      configure_sla_response_time!(seconds: 900)

      ticket = create_open_ticket!(responder_id: admin_user.id)

      travel_to sunday.change(hour: 18, min: 0, sec: 0)
      add_agent_public_note!(ticket)
      touch_ticket!(ticket, priority: 2)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(100)
      expect(scores[:xla]).to     eq(100)
    end

    it 'TC-61816040: multi-tier penalties — only the largest matching tier fires',
       testID: 'TC-61816040' do
      policy_with_quality_rules!(
        metric: :fr_due_by,
        deductions: [
          q_penalty_frt_gt(300, score: -40), # Tier 3 — > 3× SLA
          q_penalty_frt_gt(200, score: -20), # Tier 2 — > 2× SLA
          q_penalty_frt_gt(100, score: -10)  # Tier 1 — > 1× SLA
        ]
      )

      travel_to frt_t0
      configure_sla_response_time!(seconds: 900)

      ticket = create_open_ticket!(responder_id: admin_user.id)

      # Agent replies at 46 min → fr_due_by ≈ 306.7% → all 3 tiers match.
      # Severity-first ordering means -40 (Tier 3) fires first.
      travel_to frt_t0 + 46.minutes
      add_agent_public_note!(ticket)
      touch_ticket!(ticket, priority: 2)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(60)
      expect(scores[:xla]).to     eq(60)
    end

    it 'TC-61816041: multi-tier rewards — only the largest matching tier fires (clamped)',
       testID: 'TC-61816041' do
      policy_with_quality_rules!(
        metric: :fr_due_by,
        rewards: [
          q_reward_frt_lt(50,  score: 40), # Tier 3 — < 0.5× SLA
          q_reward_frt_lt(100, score: 20), # Tier 2 — < 1× SLA
          q_reward_frt_lt(200, score: 10)  # Tier 1 — < 2× SLA
        ]
      )

      travel_to frt_t0
      configure_sla_response_time!(seconds: 900)

      ticket = create_open_ticket!(responder_id: admin_user.id)

      # Agent replies at 7 min → fr_due_by ≈ 46.7% → all 3 reward tiers
      # match. Generosity-first ordering means +40 fires first.
      travel_to frt_t0 + 7.minutes
      add_agent_public_note!(ticket)
      touch_ticket!(ticket, priority: 2)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(100) # 100 + 40 → clamp 100
      expect(scores[:xla]).to     eq(100)
    end
  end
end
