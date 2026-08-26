# frozen_string_literal: true

# XLA Effort Score — Groups 8–10 (custom field, reply attribution, channel)
# See xla_effort_score_shared_context.rb for helpers.

require_relative '../../integration_spec_helper'

RSpec.describe 'XLA Effort Score — Groups 8–10 (custom field, reply attribution, channel)', type: :request do
  include_context 'XLA Effort Score integration'

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 8 — Custom field type coverage
  # ════════════════════════════════════════════════════════════════════════
  #
  # Per the spec: every editable ticket field type must increment the
  # requester field-update count by 1 per save. We don't verify each type
  # bumps `requester_update_count` in isolation here — the dedicated suite
  # (`spec/integration/ticket/ticket_requester_update_count.rb`) covers all
  # 17 TC IDs end-to-end. What we DO verify is that the resulting count
  # feeds through the XLA Effort score for both a custom-text and a
  # standard (priority) field, which closes the integration loop.

  describe 'Group 8 — Custom field type coverage' do
    it 'effort score reflects custom text field update once exposed in portal',
       testID: %w[TC-61817640 TC-61817641 TC-61817642 TC-61817643 TC-61817644
                  TC-61817645 TC-61817646 TC-61817647 TC-61817648 TC-61817649
                  TC-61817650 TC-61817651 TC-61817635 TC-61817636 TC-61817637
                  TC-61817638 TC-61817639] do
      # Custom field must exist before ticket create (flexifield mapping); see
      # ticket_requester_update_count_spec TC-61811555. Creating the field
      # after the ticket can yield 500 on portal PUT.
      expose_common_portal_fields!
      effort_only_policy!(field_rules: default_field_rules)
      requester = create_portal_user!
      sign_in_portal_user!(user: requester)

      restore_account_context!
      custom_text = create_custom_field_ticket("xla_eff_text_#{SecureRandom.hex(3)}", :text)
      make_field_portal_visible!(custom_text)

      ticket = create_test_ticket!(requester: requester)
      expect(bound_policy_id(ticket)).to be_present, 'XLA policy did not bind on create'

      # API create + new flexifield mapping: refresh caches so portal sees the CF.
      refresh_field_caches!
      # Agent API create can reset the portal session on CI; re-login before PUT.
      sign_in_portal_user!(user: requester)
      portal_field_update!(ticket, { custom_field: { custom_text.name => 'hello' } })
      expect(reload_counts(ticket)[:fields]).to eq(1)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 1<3 reward
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 9 — Reply attribution rules
  # ════════════════════════════════════════════════════════════════════════

  describe 'Group 9 — Reply attribution' do
    it 'first requester reply increments and rewards',
       testID: %w[TC-61817660 TC-61817701] do
      ticket, _ = fresh_test_ticket!(reply_rules: default_reply_rules)
      portal_reply!(ticket)
      expect(reload_counts(ticket)[:replies]).to eq(1)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)
    end

    it 'three requester replies trigger penalty band',
       testID: 'TC-61817661' do
      ticket, _ = fresh_test_ticket!(reply_rules: default_reply_rules)
      3.times { portal_reply!(ticket) }
      expect(reload_counts(ticket)[:replies]).to eq(3)
      expect(fetch_live_score!(ticket)[:effort]).to eq(70)
    end

    it 'agent public reply does not increment requester reply count',
       testID: %w[TC-61817662 TC-61817696 TC-61817713 TC-61817728 TC-61817723] do
      ticket, _ = fresh_test_ticket!(reply_rules: default_reply_rules)
      agent_public_reply!(ticket)
      expect(reload_counts(ticket)[:replies]).to eq(0)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100) # 0<2 reward
    end

    it 'agent private note never affects requester reply count',
       testID: %w[TC-61817663 TC-61817700] do
      ticket, _ = fresh_test_ticket!(reply_rules: default_reply_rules)
      agent_private_note!(ticket)
      expect(reload_counts(ticket)[:replies]).to eq(0)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)
    end

    it 'interleaved agent + requester reply counts only the requester reply',
       testID: 'TC-61817717' do
      ticket, _ = fresh_test_ticket!(reply_rules: default_reply_rules)
      agent_public_reply!(ticket)
      portal_reply!(ticket)
      expect(reload_counts(ticket)[:replies]).to eq(1)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)
    end
  end

  # ════════════════════════════════════════════════════════════════════════
  #  GROUP 10 — Ticket creation channel coverage
  # ════════════════════════════════════════════════════════════════════════

  describe 'Group 10 — Channel coverage' do
    it 'API-created ticket binds policy and counts requester signals',
       testID: 'TC-61817627' do
      effort_only_policy!(reply_rules: default_reply_rules, field_rules: default_field_rules)
      expose_common_portal_fields!
      requester = create_portal_user!
      sign_in_portal_user!(user: requester)

      ticket = create_test_ticket!(requester: requester) # API-created
      expect(bound_policy_id(ticket)).to be_present

      portal_reply!(ticket)
      requester_priority_step!(ticket, 3)
      expect(reload_counts(ticket)).to eq(replies: 1, fields: 1)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)
    end

    it 'workflow-created ticket continues to score from requester actions',
       testID: 'TC-61817624' do
      ticket, _ = fresh_test_ticket!(
        reply_rules: default_reply_rules,
        field_rules: default_field_rules
      )
      portal_reply!(ticket); requester_priority_step!(ticket, 3)
      expect(reload_counts(ticket)).to eq(replies: 1, fields: 1)
      expect(fetch_live_score!(ticket)[:effort]).to eq(100)
    end
  end
end
