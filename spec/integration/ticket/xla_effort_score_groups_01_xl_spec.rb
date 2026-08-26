# frozen_string_literal: true

# XLA Effort Score — extracted XL subset (see xla_effort_score_groups_01_spec.rb for full suite)
# See xla_effort_score_shared_context.rb for helpers.

require_relative '../../integration_spec_helper'

RSpec.describe 'XLA Effort Score — Groups 1–3 (XL subset)', type: :request do
  include_context 'XLA Effort Score integration'

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 1 — Core Scoring Behaviour
  # ════════════════════════════════════════════════════════════════════════

  describe 'Group 1 — Core scoring' do
    it 'enforces mutual exclusion between bonus and penalty per attribute',
       testID: 'TC-61817606' do
      effort_only_policy!(field_rules: default_field_rules)
      expose_common_portal_fields!
      requester = create_portal_user!
      sign_in_portal_user!(user: requester)

      # Ticket A — within reward zone (1 update).
      ticket_a = create_test_ticket!(requester: requester)
      requester_priority_step!(ticket_a, 3)
      a = fetch_live_score!(ticket_a)
      expect(reload_counts(ticket_a)[:fields]).to eq(1)
      expect(a[:effort]).to eq(100) # reward fires only

      # Ticket B — penalty zone (5 updates).
      ticket_b = create_test_ticket!(requester: requester)
      [3, 4, 1, 2, 3].each { |v| requester_priority_step!(ticket_b, v) }
      b = fetch_live_score!(ticket_b)
      expect(reload_counts(ticket_b)[:fields]).to eq(5)
      expect(b[:effort]).to eq(70) # penalty fires only
      expect(b[:xla]).to    eq(70)
    end

    it 'applies only the highest matching tier (no stacking)',
       testID: 'TC-61817607' do
      tiered_field_rules = [
        field_rule(operator: 'greater_than_or_equal', value: 6, score: -30),
        field_rule(operator: 'greater_than_or_equal', value: 3, score: -10)
      ]
      ticket, _ = fresh_test_ticket!(field_rules: tiered_field_rules)
      [3, 4, 1, 2, 3, 4, 1].each { |v| requester_priority_step!(ticket, v) } # 7 updates

      live = fetch_live_score!(ticket)
      expect(reload_counts(ticket)[:fields]).to eq(7)
      expect(live[:effort]).to eq(70)             # single -30, NOT -40
      expect(live[:xla]).to    eq(70)
    end

    it 'clamps effort score to 0..100 regardless of accumulated rule magnitudes',
       testID: 'TC-61817609' do
      # Upper clamp: two strong rewards (+50 each).
      ticket_up, _ = fresh_test_ticket!(
        reply_rules: [reply_rule(operator: 'lesser_than', value: 5, score: 50)],
        field_rules: [field_rule(operator: 'lesser_than', value: 5, score: 50)]
      )
      portal_reply!(ticket_up)
      requester_priority_step!(ticket_up, 3)
      up = fetch_live_score!(ticket_up)
      expect(up[:effort]).to eq(100), "upper clamp failed: #{up.inspect}"

      # Lower clamp: two strong penalties (-60 each), trigger both.
      # cleanup the upper-clamp policy so the lower-clamp ticket binds to the new policy.
      restore_account_context!
      cleanup_policies!(policy_type: :xla)
      ticket_dn, _ = fresh_test_ticket!(
        reply_rules: [reply_rule(operator: 'greater_than_or_equal', value: 2, score: -60)],
        field_rules: [field_rule(operator: 'greater_than_or_equal', value: 3, score: -60)]
      )
      [3, 4, 1, 2, 3].each { |v| requester_priority_step!(ticket_dn, v) } # 5 fields
      4.times { portal_reply!(ticket_dn) }                                # 4 replies
      dn = fetch_live_score!(ticket_dn)
      expect(dn[:effort]).to eq(0), "lower clamp failed: #{dn.inspect}"
    end

    it 'combines independent penalties across drivers (replies + fields)',
       testID: 'TC-61817633' do
      ticket, _ = fresh_test_ticket!(
        reply_rules: default_reply_rules,
        field_rules: default_field_rules
      )
      [3, 4, 1, 2, 3].each { |v| requester_priority_step!(ticket, v) } # 5 fields → -30
      4.times { portal_reply!(ticket) }                                # 4 replies → -30
      live = fetch_live_score!(ticket)
      expect(reload_counts(ticket)).to eq(replies: 4, fields: 5)
      expect(live[:effort]).to eq(40) # 100 - 30 - 30
      expect(live[:xla]).to    eq(40)
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 2 — Operator boundary tests (replies)
  # ════════════════════════════════════════════════════════════════════════

  describe 'Group 2 — Operator boundary (replies)' do
    it 'less_than reward exits at strict boundary; more_than penalty fires above',
       testID: 'TC-61817658' do
      ticket, _ = fresh_test_ticket!(reply_rules: [
        reply_rule(operator: 'lesser_than', value: 3, score: 20),
        reply_rule(operator: 'greater_than', value: 4, score: -25)
      ])

      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 1<3 reward
      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 2<3 reward
      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 3<3 false → neutral
      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 4>4 false
      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(75)  # 5>4 → -25
    end

    it 'lesser_than_or_equal reward fires at inclusive boundary',
       testID: 'TC-61817667' do
      ticket, _ = fresh_test_ticket!(reply_rules: [
        reply_rule(operator: 'lesser_than_or_equal', value: 2, score: 20),
        reply_rule(operator: 'greater_than',         value: 4, score: -25)
      ])

      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 1≤2
      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 2≤2
      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 3≤2 false
      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 4>4 false
      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(75)  # 5>4 → -25
    end

    it 'greater_than penalty skips boundary count',
       testID: 'TC-61817669' do
      ticket, _ = fresh_test_ticket!(reply_rules: [
        reply_rule(operator: 'lesser_than_or_equal', value: 2, score: 20),
        reply_rule(operator: 'greater_than',         value: 4, score: -25)
      ])

      4.times { portal_reply!(ticket) }
      expect(fetch_live_score!(ticket)[:effort]).to eq(100) # boundary safe
      portal_reply!(ticket)
      expect(fetch_live_score!(ticket)[:effort]).to eq(75)  # 5>4
    end

    it 'equal_to penalty fires AND clears as count passes through',
       testID: 'TC-61817679' do
      ticket, _ = fresh_test_ticket!(reply_rules: [
        reply_rule(operator: 'equals', value: 3, score: -25)
      ])

      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 1
      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 2
      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(75)  # 3 → fires
      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 4 clears
      portal_reply!(ticket); expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 5 stays
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 3 — Operator boundary tests (field updates)
  # ════════════════════════════════════════════════════════════════════════

  describe 'Group 3 — Operator boundary (field updates)' do
    it 'less_than reward exits at strict boundary; more_than penalty above',
       testID: 'TC-61817693' do
      ticket, _ = fresh_test_ticket!(field_rules: [
        field_rule(operator: 'lesser_than',  value: 3, score: 20),
        field_rule(operator: 'greater_than', value: 4, score: -25)
      ])
      boundary_field_values = [3, 4, 1, 2, 3]
      i = 0
      while i < boundary_field_values.size
        v = boundary_field_values[i]
        requester_priority_step!(ticket, v)
        eff = fetch_live_score!(ticket)[:effort]
        case i + 1
        when 1, 2, 3, 4 then expect(eff).to eq(100), "count=#{i + 1}, got #{eff}"
        when 5          then expect(eff).to eq(75),  "count=5, got #{eff}"
        end
        i += 1
      end
    end

    it 'matrix coverage of operators at count=3 for field updates',
       testID: 'TC-61817710' do
      cases = [
        # operator                  threshold  score  expected_effort_at_count_3
        ['greater_than',                 2,    -30, 70],   # 3>2 → fires
        ['greater_than_or_equal',        3,    -30, 70],   # 3≥3 → fires
        ['equals',                       3,    -30, 70],   # 3=3 → fires
        ['lesser_than',                  3,     25, 100],  # 3<3 false (no reward → 100)
        ['lesser_than_or_equal',         2,     25, 100]   # 3≤2 false (no reward → 100)
      ]
      matrix_field_step_values = [3, 4, 1]
      cases.each do |op, threshold, score, expected|
        restore_account_context!
        cleanup_policies!(policy_type: :xla)
        ticket, _ = fresh_test_ticket!(field_rules: [
          field_rule(operator: op, value: threshold, score: score)
        ])
        matrix_field_step_values.each { |v| requester_priority_step!(ticket, v) } # 3 updates
        eff = fetch_live_score!(ticket)[:effort]
        expect(eff).to eq(expected),
                       "op=#{op} threshold=#{threshold} score=#{score} expected #{expected} got #{eff}"
      end
    end
  end
end
