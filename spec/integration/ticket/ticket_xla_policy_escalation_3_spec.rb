# frozen_string_literal: true

# Manual XLA breach integration part 2: group escalation, multi-level breach, deleted agent,
# no-breach threshold (TC-61811672+, TC-61822232). Part 1: ticket_xla_policy_escalation_2_spec.rb.

require_relative 'ticket_xla_policy_escalation_spec_shared'
require_relative 'ticket_xla_policy_escalation_manual_shared_context'

RSpec.describe 'Ticket XLA policy + escalation — manual breach groups & edge cases (request)', type: :request do
  include_context 'ticket XLA policy escalation integration base'
  include_context 'ticket XLA manual breach example helpers'

  # Same context name as part 1 for stable test IDs / reporting filters.
  context 'XLA breach (manual policy + ticket per example)' do
    it 'TC-61811672 Validate when notification is configured for a Group that has no members', testID: 'TC-61811672' do
      host! @integration_account.full_domain
      @integration_account.make_current
      Workspace.primary_workspace&.make_current
      empty_xla_group = create_xla_group_with_member_user_ids_db!(
        account: @integration_account,
        workspace_display_id: workspace_display_id,
        name: "XLA-TC-61811672-#{SecureRandom.hex(4)}",
        user_ids: [agent.id]
      )
      ::AgentGroup.where(group_id: empty_xla_group.id, account_id: @integration_account.id).delete_all
      clear_xla_escalation_group_caches!(account: @integration_account, workspace_display_id: workspace_display_id)
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      esc72 = { '1' => { 'score' => 80, 'agents_id' => [], 'ag_list' => [empty_xla_group.id] } }
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811672 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: esc72
        ).merge(workspace_id: workspace_display_id)
      )
      wspace72 = ::Workspace.find_by!(display_id: workspace_display_id, account_id: @integration_account.id)
      entity72 = Struct.new(:workspace).new(wspace72)
      expect(
        Escalation::Helpers::GroupAgentResolution.calculate_agents_for_xla_level(
          { agents_id: [], ag_list: [empty_xla_group.id] },
          entity: entity72,
          escalation_config: esc72
        )
      ).to eq([])

      breach_recipient_rows = []
      allow(SlaNotifier).to receive(:send_email).and_wrap_original do |m, tick, users, ntype, ex|
        breach_recipient_rows << { user_ids: Array(users).map(&:id).sort, users_size: Array(users).size } if ntype == EmailNotification::TICKET_XLA_SCORE_BREACHED
        m.call(tick, users, ntype, ex)
      end

      t_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61811672 #{SecureRandom.hex(4)}",
        description: 'Testing',
        email: agent.email,
        status: 2,
        source: 2,
        type: 'Incident',
        workspace_id: workspace_display_id
      )
      pid = t_row['id'] || t_row['display_id']
      expect(ticket_xla_score(integration_ticket_for_display_id(pid))).to eq(100)
      manual_close_reopen!(pid)
      expect(ticket_xla_score(integration_ticket_for_display_id(pid))).to eq(70)
      expect(breach_recipient_rows).to be_empty
    end

    it 'TC-61811673 Notification configured for group and later the group is deleted', testID: 'TC-61811673' do
      @integration_account.make_current
      Workspace.primary_workspace&.make_current
      host! @integration_account.full_domain

      xla_group73 = create_xla_group_with_member_user_ids_db!(
        account: @integration_account,
        workspace_display_id: workspace_display_id,
        name: "XLA-TC-61811673-#{SecureRandom.hex(4)}",
        user_ids: [agent.id]
      )
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      esc73 = { '1' => { 'score' => 80, 'agents_id' => [], 'ag_list' => [xla_group73.id] } }
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811673 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: esc73
        ).merge(workspace_id: workspace_display_id)
      )

      ticket_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61811673 #{SecureRandom.hex(4)}",
        description: 'Testing',
        email: agent.email,
        status: 2,
        source: 2,
        type: 'Incident',
        workspace_id: workspace_display_id
      )
      public_id = ticket_row['id'] || ticket_row['display_id']

      # +Group+ destroy callbacks use +Account.current+ (e.g. +secret_groups_enabled?+); request path may clear it.
      @integration_account.make_current
      Workspace.primary_workspace&.make_current
      xla_group73.destroy
      clear_xla_escalation_group_caches!(account: @integration_account, workspace_display_id: workspace_display_id)

      breach_sends = 0
      allow(SlaNotifier).to receive(:send_email).and_wrap_original do |m, tick, users, ntype, ex|
        breach_sends += 1 if ntype == EmailNotification::TICKET_XLA_SCORE_BREACHED
        m.call(tick, users, ntype, ex)
      end

      expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(100)
      manual_close_reopen!(public_id)
      expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(70)
      expect(breach_sends).to eq(0)
    end

    it 'TC-61811678 Validate notifications when XLA score drops directly to Level 4', testID: 'TC-61811678' do
      aid = agent.id
      escalations = {
        '1' => { 'score' => 60, 'agents_id' => [aid], 'ag_list' => [] },
        '2' => { 'score' => 40, 'agents_id' => [aid], 'ag_list' => [] },
        '3' => { 'score' => 30, 'agents_id' => [aid], 'ag_list' => [] },
        '4' => { 'score' => 20, 'agents_id' => [aid], 'ag_list' => [] }
      }
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811678 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_single_reopen_85pt_drop_action_data,
          escalations: escalations
        ).merge(workspace_id: workspace_display_id)
      )
      ticket_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61811678 #{SecureRandom.hex(4)}",
        description: 'Testing',
        email: agent.email,
        status: 2,
        source: 2,
        type: 'Incident',
        workspace_id: workspace_display_id
      )
      public_id = ticket_row['id'] || ticket_row['display_id']
      t = integration_ticket_for_display_id(public_id)

      xla_mails = []
      allow(SlaNotifier).to receive(:send_email).and_wrap_original do |m, ticket, users, ntype, extra|
        xla_mails << ntype if ntype == EmailNotification::TICKET_XLA_SCORE_BREACHED
        m.call(ticket, users, ntype, extra)
      end

      expect(ticket_xla_score(t)).to eq(100)
      manual_close_reopen!(public_id)
      s = ticket_xla_score(t)
      expect(s).to be < 20
      expect(xla_mails).to all(eq(EmailNotification::TICKET_XLA_SCORE_BREACHED))
      expect(xla_mails.size).to eq(4)
    end

    it 'TC-61811674 Notification configured for an agent who is later disabled/deleted', testID: 'TC-61811674' do
      @integration_account.make_current
      # +add_test_agent+ assigns Account Admin; +User#check_for_agent_role_validity+ requires an actor with +manage_account+
      # when +User.current+ is set (avoid leaked Portal Requester from ordering).
      other_agent = begin
        previous_user_current = User.current
        User.current = agent
        add_test_agent(@integration_account, email: "xla-61811674-#{SecureRandom.hex(3)}@example.com")
      ensure
        User.current = previous_user_current
      end
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811674 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: { '1' => { 'score' => 80, 'agents_id' => [other_agent.id], 'ag_list' => [] } }
        ).merge(workspace_id: workspace_display_id)
      )
      ticket_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61811674 #{SecureRandom.hex(4)}",
        description: 'Testing',
        email: agent.email,
        status: 2,
        source: 2,
        type: 'Incident',
        workspace_id: workspace_display_id
      )
      public_id = ticket_row['id'] || ticket_row['display_id']
      t = integration_ticket_for_display_id(public_id)

      xla_mails = []
      allow(SlaNotifier).to receive(:send_email).and_wrap_original do |m, ticket, users, ntype, extra|
        xla_mails << ntype if ntype == EmailNotification::TICKET_XLA_SCORE_BREACHED
        m.call(ticket, users, ntype, extra)
      end

      # Escalation resolves recipients with +User.visible+; deleted/inactive agent must not receive mail.
      other_agent.update_columns(deleted: true, updated_at: Time.current)
      active_headers = {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(integration_admin_user)
      }

      expect(ticket_xla_score(t)).to eq(100)
      update_ticket(
        ticket_id: public_id,
        headers: active_headers,
        status: ::Ticket::TicketField::TicketStatus::CLOSED,
        resolution_notes: '<div>Closed for XLA integration test.</div>'
      )
      update_ticket(
        ticket_id: public_id,
        headers: active_headers,
        status: ::Ticket::TicketField::TicketStatus::OPEN
      )
      expect(ticket_xla_score(t)).to eq(70)
      expect(xla_mails).to be_empty
    end

    it 'TC-61822232 Verify no XLA breach notification is sent when XLA score remains below the breach threshold', testID: 'TC-61822232' do
      # Default first-reopen score 70; level-1 +score+ 50 means breach only when +xla_score < 50+ → no breach, no mail.
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61822232 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: { '1' => { 'score' => 50, 'agents_id' => [agent.id], 'ag_list' => [] } }
        ).merge(workspace_id: workspace_display_id)
      )
      ticket_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61822232 #{SecureRandom.hex(4)}",
        description: 'Testing',
        email: agent.email,
        status: 2,
        source: 2,
        type: 'Incident',
        workspace_id: workspace_display_id
      )
      public_id = ticket_row['id'] || ticket_row['display_id']

      xla_mails = []
      allow(SlaNotifier).to receive(:send_email).and_wrap_original do |m, ticket, users, ntype, extra|
        xla_mails << ntype if ntype == EmailNotification::TICKET_XLA_SCORE_BREACHED
        m.call(ticket, users, ntype, extra)
      end

      expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(100)
      manual_close_reopen!(public_id)
      expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(70)
      expect(xla_mails).to be_empty
    end

    it 'TC-61822355 Notification when persisted score crosses L1 only after ticket matches policy 2 (L1 not yet hit under policy 1)',
       testID: 'TC-61822355' do
      @integration_account.make_current
      Workspace.primary_workspace&.make_current
      host! @integration_account.full_domain

      ws_row = { name: 'workspace_id', operator: 'is', value: workspace_display_id.to_s, evaluate_on: 'ticket' }
      p1 = { name: 'priority', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'choicelist_not_empty' }
      p3 = { name: 'priority', operator: 'is', value: '3', evaluate_on: 'ticket', field_type: 'choicelist_not_empty' }
      condition_policy1 = { all: [ws_row, p1] }
      condition_policy2 = { all: [ws_row, p3] }

      esc60 = { '1' => { 'score' => 60, 'agents_id' => [agent.id], 'ag_list' => [] } }
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      policy1 = create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61822355 P1 #{SecureRandom.hex(4)}",
          condition_data: condition_policy1,
          action_data: build_default_reopen_deduction_action_data,
          escalations: esc60
        ).merge(workspace_id: workspace_display_id, position: 1)
      )
      policy2 = create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61822355 P2 #{SecureRandom.hex(4)}",
          condition_data: condition_policy2,
          action_data: build_default_reopen_deduction_action_data,
          escalations: esc60
        ).merge(workspace_id: workspace_display_id, position: 2)
      )

      xla_mails = []
      breach_ticket_policy_ids = []
      allow(SlaNotifier).to receive(:send_email).and_wrap_original do |m, ticket, users, ntype, extra|
        if ntype == EmailNotification::TICKET_XLA_SCORE_BREACHED
          xla_mails << ntype
          breach_ticket_policy_ids << ticket.reload.xla_policy_id
        end
        m.call(ticket, users, ntype, extra)
      end

      ticket_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61822355 #{SecureRandom.hex(4)}",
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
      expect(t.reload.xla_policy_id).to eq(policy1.id)

      manual_close_reopen!(public_id)
      expect(ticket_xla_score(t)).to eq(70)
      expect(xla_mails).to be_empty

      update_ticket(ticket_id: public_id, headers: api_headers, priority: 3)
      t.reload
      expect(t.xla_policy_id).to eq(policy2.id)

      manual_close_reopen!(public_id)
      expect(ticket_xla_score(t)).to eq(50)
      expect(xla_mails).to eq([EmailNotification::TICKET_XLA_SCORE_BREACHED])
      expect(breach_ticket_policy_ids).to eq([policy2.id])
    end
  end
end
