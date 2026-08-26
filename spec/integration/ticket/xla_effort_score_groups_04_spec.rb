# frozen_string_literal: true

# XLA Effort Score — Groups 11–13 (identity, topology, role)
# See xla_effort_score_shared_context.rb for helpers.

require_relative '../../integration_spec_helper'

RSpec.describe 'XLA Effort Score — Groups 11–13 (identity, topology, role)', type: :request do
  include_context 'XLA Effort Score integration'

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 11 — Requester identity & change scenarios
  # ════════════════════════════════════════════════════════════════════════
  #
  # The product rule under test: only the *current ticket requester*'s
  # signals (replies / field updates) count. Deactivation freezes counts;
  # reactivation resumes accumulating from that baseline. Cases that the
  # markdown explicitly tags as "document product behaviour" (cumulative
  # vs B-only after a requester change) are validated against the
  # observed cumulative attribution.

  describe 'Group 11 — Identity scenarios' do
    it 'non-requester portal updates do not increment requester count',
       testID: 'TC-61817671' do
      ticket, requester_a = fresh_test_ticket!(field_rules: default_field_rules)
      restore_account_context!

      # A second user (requester B) attempts a field update via portal.
      requester_b = create_portal_user!(email_prefix: 'shared')
      sign_in_portal_user!(user: requester_b)
      put "/support/v2/tickets/#{ticket.display_id}.json",
          params:  { helpdesk_ticket: { priority: 3 } }.to_json,
          headers: portal_headers
      # B is not the requester — server may 200 or 403 but in either
      # case the requester counter stays at zero.
      expect(reload_counts(ticket)[:fields]).to eq(0)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)

      # Verify A is still the requester.
      restore_account_context!
      expect(ticket.reload.requester_id).to eq(requester_a.id)
    end

    it 'changing requester from A to B preserves cumulative ticket counts',
       testID: %w[TC-61817673 TC-61817718] do
      ticket, _requester_a = fresh_test_ticket!(field_rules: default_field_rules)
      [3, 4].each { |v| requester_priority_step!(ticket, v) } # A: 2 fields
      expect(reload_counts(ticket)[:fields]).to eq(2)

      restore_account_context!
      requester_b = create_portal_user!(email_prefix: 'reqb')
      agent_field_update!(ticket, requester_id: requester_b.id)
      restore_account_context!
      expect(ticket.reload.requester_id).to eq(requester_b.id)

      sign_in_portal_user!(user: requester_b)
      requester_priority_step!(ticket, 1) # B: 1 field
      # Cumulative attribution → ticket-level count is preserved
      # (A's 2 + B's 1 = 3 ≥ 3 → −30 penalty).
      expect(reload_counts(ticket)[:fields]).to eq(3)
      expect(fetch_live_score!(ticket)[:effort]).to eq(70)
    end

    it 'cumulative reply count survives requester change from A to B',
       testID: 'TC-61817674' do
      ticket, _requester_a = fresh_test_ticket!(reply_rules: default_reply_rules)
      2.times { portal_reply!(ticket) } # A: 2 replies → ≥2 penalty already

      restore_account_context!
      requester_b = create_portal_user!(email_prefix: 'reqb')
      agent_field_update!(ticket, requester_id: requester_b.id)
      sign_in_portal_user!(user: requester_b)
      portal_reply!(ticket) # B: 1 reply
      expect(reload_counts(ticket)[:replies]).to eq(3)
      expect(fetch_live_score!(ticket)[:effort]).to eq(70)
    end

    it 'requester change on a closed ticket leaves the locked score intact',
       testID: 'TC-61817708' do
      ticket, _ = fresh_test_ticket!(reply_rules: default_reply_rules)
      portal_reply!(ticket) # 1 reply → reward
      resolve_ticket!(ticket); close_ticket!(ticket)
      locked = persisted_scores(ticket)[:effort]

      restore_account_context!
      new_requester = create_portal_user!(email_prefix: 'newreq')
      # Closed tickets generally don't permit field edits — we just
      # confirm the locked score is unchanged regardless of attempt.
      put "/api/v2/tickets/#{ticket.display_id}",
          params:  { requester_id: new_requester.id }.to_json,
          headers: api_headers
      expect(persisted_scores(ticket)[:effort]).to eq(locked)
    end

    it 'requester deactivation freezes historical counts on the ticket',
       testID: 'TC-61817685' do
      ticket, requester = fresh_test_ticket!(
        reply_rules: default_reply_rules,
        field_rules: default_field_rules
      )
      portal_reply!(ticket)                       # replies = 1
      [3, 4].each { |v| requester_priority_step!(ticket, v) } # fields = 2
      pre = reload_counts(ticket)
      pre_score = fetch_live_score!(ticket)[:effort]
      expect(pre).to eq(replies: 1, fields: 2)
      expect(pre_score).to eq(100) # both rewards fire

      restore_account_context!
      requester.update!(deleted: true) if requester.respond_to?(:deleted=)
      requester.update!(active: false)

      expect(reload_counts(ticket)).to eq(pre)
      expect(fetch_live_score!(ticket)[:effort]).to eq(pre_score)
    end

    it 'reactivating requester resumes accumulation from the locked baseline',
       testID: 'TC-61817726' do
      ticket, requester = fresh_test_ticket!(reply_rules: default_reply_rules)
      2.times { portal_reply!(ticket) } # 2 replies (≥2 → already penalty)
      [3, 4].each { |v| requester_priority_step!(ticket, v) } # 2 fields (no field rule, no effect)
      expect(reload_counts(ticket)[:replies]).to eq(2)

      restore_account_context!
      requester.update!(active: false)
      expect(reload_counts(ticket)[:replies]).to eq(2)

      requester.update!(active: true)
      sign_in_portal_user!(user: requester)
      portal_reply!(ticket)
      expect(reload_counts(ticket)[:replies]).to eq(3)
      expect(fetch_live_score!(ticket)[:effort]).to eq(70)
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 12 — Ticket topology
  # ════════════════════════════════════════════════════════════════════════
  #
  # A handful of these (workspace move, requestor change, policy rebind)
  # are explicit "document product behavior" cases in the spec. We cover
  # the deterministic ones below.

  describe 'Group 12 — Topology' do
    it 'two tickets by same requester accumulate counts independently',
       testID: %w[TC-61817682 TC-61817691] do
      effort_only_policy!(field_rules: default_field_rules)
      expose_common_portal_fields!
      requester = create_portal_user!
      sign_in_portal_user!(user: requester)

      ticket_a = create_test_ticket!(requester: requester)
      ticket_b = create_test_ticket!(requester: requester)

      [3, 4, 1, 2, 3].each { |v| requester_priority_step!(ticket_a, v) } # 5
      [3, 4].each            { |v| requester_priority_step!(ticket_b, v) } # 2

      expect(reload_counts(ticket_a)[:fields]).to eq(5)
      expect(reload_counts(ticket_b)[:fields]).to eq(2)
      expect(fetch_live_score!(ticket_a)[:effort]).to eq(70)
      expect(fetch_live_score!(ticket_b)[:effort]).to eq(100)
    end

    it 'department change by agent does not reset requester counts',
       testID: 'TC-61817730' do
      ticket, _ = fresh_test_ticket!(
        reply_rules: default_reply_rules,
        field_rules: default_field_rules
      )
      portal_reply!(ticket); requester_priority_step!(ticket, 3)
      pre = reload_counts(ticket)

      restore_account_context!
      dept = account.departments.order(:id).first ||
             FactoryBot.create(:ws_department, account_id: account.id)
      agent_field_update!(ticket, department_id: dept.id)
      expect(reload_counts(ticket)).to eq(pre) # unchanged
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 13 — Role / capacity edge cases
  # ════════════════════════════════════════════════════════════════════════

  describe 'Group 13 — Role and capacity' do
    it 'reporter (admin) replies are excluded; requester replies count',
       testID: %w[TC-61817740 TC-61817742] do
      ticket, _ = fresh_test_ticket!(reply_rules: default_reply_rules)
      agent_public_reply!(ticket, agent_user: admin_user) # reporter
      expect(reload_counts(ticket)[:replies]).to eq(0)

      portal_reply!(ticket) # requester
      expect(reload_counts(ticket)[:replies]).to eq(1)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)
    end

    it 'requester == reporter (same person) reply counts once',
       testID: 'TC-61817741' do
      ticket, _ = fresh_test_ticket!(reply_rules: default_reply_rules)
      portal_reply!(ticket)
      expect(reload_counts(ticket)[:replies]).to eq(1)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)
    end
  end
end
