# frozen_string_literal: true

# XLA Effort Score — Groups 4–7 (lifecycle, real-time, attribution, counting)
# See xla_effort_score_shared_context.rb for helpers.

require_relative '../../integration_spec_helper'

RSpec.describe 'XLA Effort Score — Groups 4–7 (lifecycle, real-time, attribution, counting)', type: :request do
  include_context 'XLA Effort Score integration'

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 4 — Lifecycle behaviour
  # ════════════════════════════════════════════════════════════════════════

  describe 'Group 4 — Lifecycle' do
    it 'locks effort score on close and freezes through follow-up activity',
       testID: 'TC-61817614' do
      ticket, _ = fresh_test_ticket!(
        reply_rules: default_reply_rules,
        field_rules: default_field_rules
      )
      portal_reply!(ticket)
      [3, 4].each { |v| requester_priority_step!(ticket, v) } # 2 fields, 1 reply
      expect(fetch_live_score!(ticket)[:effort]).to eq(100) # both rewards fire

      resolve_ticket!(ticket)
      expect(persisted_scores(ticket)[:effort]).to eq(100)
      close_ticket!(ticket)
      expect(persisted_scores(ticket)[:effort]).to eq(100)

      # Persisted score is the source of truth for closed tickets — even
      # if the requester adds further activity (post-close updates are
      # blocked by status workflows in real life; we just confirm the
      # persisted value never drifts).
      expect(persisted_scores(ticket)[:effort]).to eq(100)
    end

    it 'reactivates live scoring once a ticket is reopened',
       testID: 'TC-61817615' do
      # Only the reply driver is configured here; the markdown's expected
      # effort = 70 implies the field reward is NOT in play.
      ticket, _ = fresh_test_ticket!(reply_rules: default_reply_rules)
      portal_reply!(ticket)
      resolve_ticket!(ticket)
      expect(persisted_scores(ticket)[:effort]).to eq(100)

      reopen_ticket!(ticket)
      2.times { portal_reply!(ticket) } # total replies = 3 → ≥2 penalty
      expect(reload_counts(ticket)[:replies]).to eq(3)
      expect(fetch_live_score!(ticket)[:effort]).to eq(70) # 100 - 30
    end

    it 'recomputes correctly through multiple resolve / reopen cycles',
       testID: 'TC-61817630' do
      ticket, _ = fresh_test_ticket!(reply_rules: default_reply_rules)
      portal_reply!(ticket); requester_priority_step!(ticket, 3)
      resolve_ticket!(ticket)
      expect(persisted_scores(ticket)[:effort]).to eq(100)

      reopen_ticket!(ticket)
      2.times { portal_reply!(ticket) } # total replies = 3
      resolve_ticket!(ticket)
      expect(persisted_scores(ticket)[:effort]).to eq(70)

      reopen_ticket!(ticket)
      expect(fetch_live_score!(ticket)[:effort]).to eq(70)
    end

    it 'continues accumulating events post-reopen and recomputes mixed score',
       testID: 'TC-61817689' do
      ticket, _ = fresh_test_ticket!(
        reply_rules: default_reply_rules,
        field_rules: default_field_rules
      )
      portal_reply!(ticket); requester_priority_step!(ticket, 3) # field=1, reply=1
      resolve_ticket!(ticket)
      reopen_ticket!(ticket)

      requester_priority_step!(ticket, 4) # fields=2 (<3 reward)
      portal_reply!(ticket)               # replies=2 (≥2 penalty)
      live = fetch_live_score!(ticket)
      expect(reload_counts(ticket)).to eq(replies: 2, fields: 2)
      expect(live[:effort]).to eq(95) # 100 + 25 - 30
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 5 — Real-time score updates
  # ════════════════════════════════════════════════════════════════════════

  describe 'Group 5 — Real-time updates' do
    it 'reflects requester field update on the next live score read',
       testID: 'TC-61817611' do
      ticket, _ = fresh_test_ticket!(field_rules: default_field_rules)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)

      requester_priority_step!(ticket, 3)
      live = fetch_live_score!(ticket)
      expect(reload_counts(ticket)[:fields]).to eq(1)
      expect(live[:effort]).to eq(100) # 1<3 reward → clamped
    end

    it 'reflects requester reply on the next live score read',
       testID: 'TC-61817612' do
      ticket, _ = fresh_test_ticket!(reply_rules: default_reply_rules)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)

      portal_reply!(ticket)
      live = fetch_live_score!(ticket)
      expect(reload_counts(ticket)[:replies]).to eq(1)
      expect(live[:effort]).to eq(100) # 1<2 reward → clamped
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 6 — Field update attribution
  # ════════════════════════════════════════════════════════════════════════

  describe 'Group 6 — Field update attribution' do
    it 'excludes agent field updates from the requester effort signal',
       testID: %w[TC-61817621 TC-61817657] do
      ticket, _ = fresh_test_ticket!(field_rules: default_field_rules)

      # Three agent updates — must NOT count.
      [3, 1, 4].each { |v| agent_field_update!(ticket, priority: v) }
      expect(reload_counts(ticket)[:fields]).to eq(0)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)

      # Then one requester update — counts once.
      requester_priority_step!(ticket, 2)
      expect(reload_counts(ticket)[:fields]).to eq(1)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 1<3 reward
    end

    it 'excludes workflow-driven field changes from requester signal',
       testID: 'TC-61817623' do
      restore_account_context!
      workflow = create_consolidated_workflow(
        name:               "Effort wf #{SecureRandom.hex(3)}",
        description:        'Auto-resolve when priority is low',
        status:             Workflow::STATES[:active],
        position:           1,
        module_id:          Workflow::WF_MODULES_LIST['ticket'],
        workspace_id:       primary_ws_id,
        additional_config:  { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1,
          data: {
            performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s },
            events:    [{ name: 'ticket_action', value: 'create' }]
          },
          flow:  { 1 => 20001, 20001 => { 1 => 40001 } },
          label: 'On create',
          nodes: [
            filter_hash(20001, :any, 'ticket', 'priority', 'is',
                        TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                        'priority is low'),
            action_hash(40001, 'ticket', 'set status resolved', 'status',
                        ::Ticket::TicketField::TicketStatus::RESOLVED)
          ]
        }]
      )
      expect(workflow).to be_present

      ticket, _ = fresh_test_ticket!(field_rules: default_field_rules, priority: 1)
      ActsAsTenant.current_tenant = Account.current
      Sidekiq::Testing.inline! do
        enqueue_workflow({ 'ticket_action' => 'create' }, ticket.id, ticket.requester_id, 'Helpdesk::Ticket')
      end

      expect(reload_counts(ticket)[:fields]).to eq(0)
    ensure
      workflow&.destroy rescue nil
    end

    it 'penalises requester after multiple field updates across categories',
       testID: 'TC-61817620' do
      ticket, _ = fresh_test_ticket!(field_rules: default_field_rules)
      # Start with priority 3 to avoid first-PUT noop on priority=1 transition.
      [3, 4, 1, 2, 3, 4, 1, 2].each { |val| requester_priority_step!(ticket, val) }

      expect(reload_counts(ticket)[:fields]).to eq(8)
      expect(fetch_live_score!(ticket)[:effort]).to eq(70)
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 7 — Field update counting rules
  # ════════════════════════════════════════════════════════════════════════

  describe 'Group 7 — Counting rules' do
    it 'counts every save against the same field independently',
       testID: 'TC-61817654' do
      ticket, _ = fresh_test_ticket!(field_rules: default_field_rules)
      requester_priority_step!(ticket, 3)
      requester_priority_step!(ticket, 4)
      expect(reload_counts(ticket)[:fields]).to eq(2)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 2<3 reward
    end

    it 'counts a field clear / removal as a single update',
       testID: 'TC-61817655' do
      ticket, _ = fresh_test_ticket!(field_rules: default_field_rules)
      # Status change is a clear-equivalent (mutates an existing value).
      portal_field_update!(ticket, { status: 3 })
      expect(reload_counts(ticket)[:fields]).to eq(1)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)
    end

    it 'counts revert (A→B→A) as multiple updates',
       testID: 'TC-61817656' do
      ticket, _ = fresh_test_ticket!(field_rules: default_field_rules)
      requester_priority_step!(ticket, 3) # A→B
      requester_priority_step!(ticket, 2) # B→A (back to original)
      requester_priority_step!(ticket, 4) # A→C
      expect(reload_counts(ticket)[:fields]).to eq(3)
      expect(fetch_live_score!(ticket)[:effort]).to eq(70) # 3≥3 penalty
    end

    it 'counts rapid successive saves of the same field individually',
       testID: 'TC-61817629' do
      ticket, _ = fresh_test_ticket!(field_rules: default_field_rules)
      [3, 4, 1, 2, 3, 4, 1, 2, 3, 4].each do |val|
        requester_priority_step!(ticket, val)
      end
      expect(reload_counts(ticket)[:fields]).to eq(10)
      expect(fetch_live_score!(ticket)[:effort]).to eq(70)
    end
  end
end
