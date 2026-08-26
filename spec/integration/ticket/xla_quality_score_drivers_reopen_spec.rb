# frozen_string_literal: true

# XLA Quality Score — Driver 3 (reopen rate).

require_relative '../../integration_spec_helper'

RSpec.describe 'XLA Quality Score — Reopen rate', type: :request do
  include_context 'XLA Quality Score integration'

  # ════════════════════════════════════════════════════════════════════════
  #  DRIVER 3 — Reopen Rate
  # ════════════════════════════════════════════════════════════════════════

  describe 'Reopen rate' do
    let(:reopen_rules_low_threshold) do
      {
        rewards:    [q_reward_reopen_lt(2, score: 25)],
        deductions: [q_penalty_reopen_gt(4, score: -30)]
      }
    end

    let(:reopen_rules_inclusive_penalty) do
      # Penalty: Reopened ≥ 1, Reward: Reopened < 2.
      # When reopen_count = 1, deductions are evaluated FIRST (severity-first
      # ordering inside the metric block) so penalty wins → -30, no reward.
      {
        rewards:    [q_reward_reopen_lt(2, score: 25)],
        deductions: [q_penalty_reopen_gte(1, score: -30)]
      }
    end

    it 'TC-61816043: created Resolved, no reopens → reward fires (clamped 100)',
       testID: 'TC-61816043' do
      policy_with_quality_rules!(metric: :reopen_rate, **reopen_rules_low_threshold)

      ticket = create_ticket_with_status!(status: 4, responder_id: admin_user.id)
      expect(bound_policy_id(ticket)).to be_present

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(100)
      expect(scores[:xla]).to     eq(100)
    end

    it 'TC-61816044: created Closed, no reopens → reward fires (clamped 100)',
       testID: 'TC-61816044' do
      policy_with_quality_rules!(metric: :reopen_rate, **reopen_rules_low_threshold)

      ticket = create_ticket_with_status!(status: 5, responder_id: admin_user.id)
      expect(bound_policy_id(ticket)).to be_present

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(100)
      expect(scores[:xla]).to     eq(100)
    end

    it 'TC-61816045: Resolved → reopened to Open (count=1) → reward fires',
       testID: 'TC-61816045' do
      policy_with_quality_rules!(metric: :reopen_rate, **reopen_rules_low_threshold)

      ticket = create_ticket_with_status!(status: 4, responder_id: admin_user.id)
      reopen_ticket!(ticket, status: 2)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(100)
      expect(scores[:xla]).to     eq(100)
    end

    it 'TC-61816046: Closed → reopened to Open (count=1) → reward fires',
       testID: 'TC-61816046' do
      policy_with_quality_rules!(metric: :reopen_rate, **reopen_rules_low_threshold)

      ticket = create_ticket_with_status!(status: 5, responder_id: admin_user.id)
      reopen_ticket!(ticket, status: 2)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(100)
      expect(scores[:xla]).to     eq(100)
    end

    it 'TC-61816047: Closed → reopened to Pending (count=1) → reward fires',
       testID: 'TC-61816047' do
      policy_with_quality_rules!(metric: :reopen_rate, **reopen_rules_low_threshold)

      ticket = create_ticket_with_status!(status: 5, responder_id: admin_user.id)
      reopen_ticket!(ticket, status: 3) # Pending — SLA timer paused

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(100)
      expect(scores[:xla]).to     eq(100)
    end

    it 'TC-61816048: Resolved → reopened to Pending (count=1) → reward fires',
       testID: 'TC-61816048' do
      policy_with_quality_rules!(metric: :reopen_rate, **reopen_rules_low_threshold)

      ticket = create_ticket_with_status!(status: 4, responder_id: admin_user.id)
      reopen_ticket!(ticket, status: 3)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(100)
      expect(scores[:xla]).to     eq(100)
    end

    it 'TC-61816049: Resolved → Open with penalty ≥ 1 → penalty fires (Q=70)',
       testID: 'TC-61816049' do
      policy_with_quality_rules!(metric: :reopen_rate, **reopen_rules_inclusive_penalty)

      ticket = create_ticket_with_status!(status: 4, responder_id: admin_user.id)
      reopen_ticket!(ticket, status: 2)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(70)
      expect(scores[:xla]).to     eq(70)
    end

    it 'TC-61816050: Closed → Open with penalty ≥ 1 → penalty fires (Q=70)',
       testID: 'TC-61816050' do
      policy_with_quality_rules!(metric: :reopen_rate, **reopen_rules_inclusive_penalty)

      ticket = create_ticket_with_status!(status: 5, responder_id: admin_user.id)
      reopen_ticket!(ticket, status: 2)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(70)
      expect(scores[:xla]).to     eq(70)
    end

    it 'TC-61816051: Closed → Pending with penalty ≥ 1 → penalty fires (Q=70)',
       testID: 'TC-61816051' do
      policy_with_quality_rules!(metric: :reopen_rate, **reopen_rules_inclusive_penalty)

      ticket = create_ticket_with_status!(status: 5, responder_id: admin_user.id)
      reopen_ticket!(ticket, status: 3)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(70)
      expect(scores[:xla]).to     eq(70)
    end

    it 'TC-61816052: Resolved → Pending with penalty ≥ 1 → penalty fires (Q=70)',
       testID: 'TC-61816052' do
      policy_with_quality_rules!(metric: :reopen_rate, **reopen_rules_inclusive_penalty)

      ticket = create_ticket_with_status!(status: 4, responder_id: admin_user.id)
      reopen_ticket!(ticket, status: 3)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(70)
      expect(scores[:xla]).to     eq(70)
    end

    it 'TC-61816053: multi-tier penalties — only the largest matching tier fires (count=5)',
       testID: 'TC-61816053' do
      policy_with_quality_rules!(
        metric: :reopen_rate,
        rewards:    [q_reward_reopen_lt(1, score: 25)],
        deductions: [
          q_penalty_reopen_gte(5, score: -60), # Tier 4
          q_penalty_reopen_gte(3, score: -40), # Tier 3
          q_penalty_reopen_gte(2, score: -20), # Tier 2
          q_penalty_reopen_gte(1, score: -10)  # Tier 1
        ]
      )

      ticket = create_open_ticket!(responder_id: admin_user.id)
      cycle_reopens!(ticket, count: 5)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(40) # 100 - 60
      expect(scores[:xla]).to     eq(40)
    end

    it 'TC-61816054: multi-tier rewards — only the largest matching tier fires (count=2)',
       testID: 'TC-61816054' do
      policy_with_quality_rules!(
        metric: :reopen_rate,
        rewards: [
          q_reward_reopen_lte(2, score: 60), # Tier 4
          q_reward_reopen_lte(3, score: 40), # Tier 3
          q_reward_reopen_lte(4, score: 20), # Tier 2
          q_reward_reopen_lte(5, score: 10)  # Tier 1
        ],
        deductions: [q_penalty_reopen_gt(6, score: -70)]
      )

      ticket = create_open_ticket!(responder_id: admin_user.id)
      cycle_reopens!(ticket, count: 2)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(100) # 100 + 60 → clamp 100
      expect(scores[:xla]).to     eq(100)
    end

    it 'TC-61816055: gap between reward and penalty bands → no rule fires (Q=100)',
       testID: 'TC-61816055' do
      policy_with_quality_rules!(
        metric: :reopen_rate,
        rewards: [
          q_reward_reopen_lte(1, score: 40),
          q_reward_reopen_lte(2, score: 20),
          q_reward_reopen_lte(3, score: 10)
        ],
        deductions: [
          q_penalty_reopen_gt(5, score: -20),
          q_penalty_reopen_gt(6, score: -30)
        ]
      )

      ticket = create_open_ticket!(responder_id: admin_user.id)
      cycle_reopens!(ticket, count: 4)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(100)
      expect(scores[:xla]).to     eq(100)
    end

    it 'TC-61816058: support-portal-equivalent reopen, count=4 → penalty (Q=80)',
       testID: 'TC-61816058' do
      # Reopen counter increments identically regardless of who initiated
      # the status flip — the schema_less_ticket callback fires whenever a
      # ticket transitions resolved/closed → active. We drive via the
      # public ticket update API which exercises the same callback path
      # used by Support::V2::TicketsController on a customer reply.
      policy_with_quality_rules!(
        metric: :reopen_rate,
        rewards:    [q_reward_reopen_lte(2, score: 40)],
        deductions: [q_penalty_reopen_gt(3, score: -20)]
      )

      ticket = create_open_ticket!(responder_id: admin_user.id)
      cycle_reopens!(ticket, count: 4)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(80)
      expect(scores[:xla]).to     eq(80)
    end

    it 'TC-61816059: support-portal-equivalent reopen, count=1 → reward (Q=100)',
       testID: 'TC-61816059' do
      policy_with_quality_rules!(
        metric: :reopen_rate,
        rewards:    [q_reward_reopen_lte(2, score: 40)],
        deductions: [q_penalty_reopen_gt(3, score: -20)]
      )

      ticket = create_open_ticket!(responder_id: admin_user.id)
      cycle_reopens!(ticket, count: 1)

      scores = persisted_scores(ticket)
      expect(scores[:quality]).to eq(100) # 100 + 40 → clamp
      expect(scores[:xla]).to     eq(100)
    end
  end
end
