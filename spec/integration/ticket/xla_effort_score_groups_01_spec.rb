# frozen_string_literal: true

# XLA Effort Score — Groups 1–3 (core + operator boundaries)
# See xla_effort_score_shared_context.rb for helpers.

require_relative '../../integration_spec_helper'

RSpec.describe 'XLA Effort Score — Groups 1–3 (core + operator boundaries)', type: :request do
  include_context 'XLA Effort Score integration'

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 1 — Core Scoring Behaviour
  # ════════════════════════════════════════════════════════════════════════

  describe 'Group 1 — Core scoring' do
    it 'applies reward when requester replies are within reward threshold',
       testID: 'TC-61817604' do
      ticket, _ = fresh_test_ticket!(reply_rules: default_reply_rules)
      portal_reply!(ticket)

      live = fetch_live_score!(ticket)
      expect(reload_counts(ticket)[:replies]).to eq(1)
      expect(live[:effort]).to eq(100) # 100 + 25 → clamped
      expect(live[:xla]).to    eq(100)
    end

    it 'applies penalty when requester replies exceed configured threshold',
       testID: 'TC-61817605' do
      ticket, _ = fresh_test_ticket!(reply_rules: default_reply_rules)
      4.times { portal_reply!(ticket) }

      live = fetch_live_score!(ticket)
      expect(reload_counts(ticket)[:replies]).to eq(4)
      expect(live[:effort]).to eq(70) # 100 - 30
      expect(live[:xla]).to    eq(70)
    end

    it 'computes weighted XLA across all three pillars',
       testID: 'TC-61817608' do
      # E gets a clear penalty (-30 → 70). R/Q stay at default 100 (their
      # structural deductions never fire). Composite = 0.3*100 + 0.3*100 + 0.4*70 = 88.
      effort_only_policy!(
        field_rules: [field_rule(operator: 'greater_than_or_equal', value: 3, score: -30)],
        weightages:  { reliability: 30, quality: 30, effort: 40 }
      )
      expose_common_portal_fields!
      requester = create_portal_user!
      sign_in_portal_user!(user: requester)
      ticket = create_test_ticket!(requester: requester)
      [3, 4, 1, 2, 3].each { |v| requester_priority_step!(ticket, v) }

      live = fetch_live_score!(ticket)
      expect(reload_counts(ticket)[:fields]).to eq(5)
      expect(live[:effort]).to      eq(70)
      expect(live[:reliability]).to eq(100)
      expect(live[:quality]).to     eq(100)
      expect(live[:xla]).to         eq(88)
    end

    it 'isolates effort penalty from quality / reliability themes',
       testID: 'TC-61817610' do
      # R/Q weighted positively but their structural deductions never fire,
      # so they stay at 100. E gets the field-update penalty.
      effort_only_policy!(
        field_rules: [field_rule(operator: 'greater_than_or_equal', value: 3, score: -30)],
        weightages:  { reliability: 30, quality: 30, effort: 40 }
      )
      expose_common_portal_fields!
      requester = create_portal_user!
      sign_in_portal_user!(user: requester)
      ticket = create_test_ticket!(requester: requester)
      [3, 4, 1, 2, 3].each { |v| requester_priority_step!(ticket, v) }

      live = fetch_live_score!(ticket)
      expect(live[:effort]).to      eq(70)
      expect(live[:quality]).to     eq(100)
      expect(live[:reliability]).to eq(100)
    end

    it 'rewards both metrics when requester does no work',
       testID: 'TC-61817628' do
      ticket, _ = fresh_test_ticket!(
        reply_rules: default_reply_rules,
        field_rules: default_field_rules
      )
      live = fetch_live_score!(ticket)
      expect(reload_counts(ticket)).to eq(replies: 0, fields: 0)
      expect(live[:effort]).to eq(100)
      expect(live[:xla]).to    eq(100)
    end

    it 'remains at default when single reply triggers reward and no field updates',
       testID: 'TC-61817619' do
      ticket, _ = fresh_test_ticket!(
        reply_rules: default_reply_rules,
        field_rules: default_field_rules
      )
      portal_reply!(ticket)
      live = fetch_live_score!(ticket)
      expect(reload_counts(ticket)).to eq(replies: 1, fields: 0)
      expect(live[:effort]).to eq(100)
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 2 — Operator boundary tests (replies)
  # ════════════════════════════════════════════════════════════════════════

  describe 'Group 2 — Operator boundary (replies)' do
    it 'greater_than_or_equal penalty fires at inclusive boundary',
       testID: 'TC-61817670' do
      ticket, _ = fresh_test_ticket!(reply_rules: [
        reply_rule(operator: 'lesser_than_or_equal', value: 2, score: 20),
        reply_rule(operator: 'greater_than_or_equal', value: 5, score: -25)
      ])

      4.times { portal_reply!(ticket) }
      expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 4≥5 false
      portal_reply!(ticket)
      expect(fetch_live_score!(ticket)[:effort]).to eq(75)  # 5≥5 → fires
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 3 — Operator boundary tests (field updates)
  # ════════════════════════════════════════════════════════════════════════

  describe 'Group 3 — Operator boundary (field updates)' do
    it 'lesser_than_or_equal reward fires at inclusive boundary for fields',
       testID: 'TC-61817695' do
      ticket, _ = fresh_test_ticket!(field_rules: [
        field_rule(operator: 'lesser_than_or_equal', value: 2, score: 20),
        field_rule(operator: 'greater_than',          value: 4, score: -25)
      ])
      [3, 4, 1].each { |v| requester_priority_step!(ticket, v) }       # 3 → boundary exit
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)
      [2, 3].each { |v| requester_priority_step!(ticket, v) }          # 5 fields total
      expect(fetch_live_score!(ticket)[:effort]).to eq(75)
    end

    it 'greater_than penalty skips boundary for fields',
       testID: 'TC-61817702' do
      ticket, _ = fresh_test_ticket!(field_rules: [
        field_rule(operator: 'lesser_than_or_equal', value: 2, score: 20),
        field_rule(operator: 'greater_than',         value: 4, score: -25)
      ])
      [3, 4, 1, 2].each { |v| requester_priority_step!(ticket, v) }
      expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 4>4 false
      requester_priority_step!(ticket, 3)
      expect(fetch_live_score!(ticket)[:effort]).to eq(75)  # 5>4
    end

    it 'greater_than_or_equal penalty fires at inclusive boundary for fields',
       testID: 'TC-61817703' do
      ticket, _ = fresh_test_ticket!(field_rules: [
        field_rule(operator: 'lesser_than_or_equal',  value: 2, score: 20),
        field_rule(operator: 'greater_than_or_equal', value: 5, score: -25)
      ])
      [3, 4, 1, 2].each { |v| requester_priority_step!(ticket, v) }
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)
      requester_priority_step!(ticket, 3)
      expect(fetch_live_score!(ticket)[:effort]).to eq(75)
    end

    it 'equal_to penalty fires AND clears for fields',
       testID: 'TC-61817704' do
      ticket, _ = fresh_test_ticket!(field_rules: [
        field_rule(operator: 'equals', value: 3, score: -25)
      ])
      equal_to_field_values = [3, 4, 1, 2, 3]
      i = 0
      while i < equal_to_field_values.size
        v = equal_to_field_values[i]
        requester_priority_step!(ticket, v)
        eff = fetch_live_score!(ticket)[:effort]
        case i + 1
        when 1, 2 then expect(eff).to eq(100)
        when 3    then expect(eff).to eq(75)  # =3 fires
        when 4, 5 then expect(eff).to eq(100) # clears past 3
        end
        i += 1
      end
    end
  end
end
