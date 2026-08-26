# frozen_string_literal: true

# Workspace seed / Admin list cases (TC-61811610, TC-61811627, TC-61811628, TC-61822357, TC-61822358) and
# primary-workspace +XLA policy + v2 ticket+ flows (incl. TC-61811615). See header in
# ticket_xla_policy_escalation_spec_shared.rb for shared setup. Manual breach scenarios:
# ticket_xla_policy_escalation_2_spec.rb, ticket_xla_policy_escalation_3_spec.rb, ticket_xla_policy_escalation_4_spec.rb.

require_relative 'ticket_xla_policy_escalation_spec_shared'

RSpec.describe 'Ticket XLA policy + escalation — workspace seed & v2 ticket (request)', type: :request do
  include_context 'ticket XLA policy escalation integration base'
  # --- Isolated: new workspace, no shared +integration_prereq_state+ -----------------
  it 'seeds XLA breach email template on new workspace; Admin list includes it (agent_and_requester_notification)',
     testID: 'TC-61811610' do
    new_workspace = nil
    make_account_current do |account|
      allow(account).to receive(:itsm_ticket_xla_policy?).and_return(true)
      @account = account
      new_workspace = create_workspace(name: "XLA-TC-61811610-#{SecureRandom.hex(4)}")
      new_workspace.make_current
    end

    xla_row = Itil::EmailNotification.find_by(
      account_id: Account.current.id,
      workspace_id: new_workspace.display_id,
      notification_type: xla_breach_notification_type
    )
    expect(xla_row).to be_present, 'expected workspace seed to create TICKET_XLA_SCORE_BREACHED (Seeds::Workspace::Itsm::EmailNotifications)'
    agent_list = agent_ticket_notifications_from_email_admin_list(new_workspace)
    expect(agent_list.map(&:notification_type)).to include(xla_breach_notification_type)
  end

  it 'TC-61811627 Verify the notification template name displays as "XLA Breach Notification" in the email notifications list',
     testID: 'TC-61811627' do
    new_workspace = nil
    make_account_current do |account|
      allow(account).to receive(:itsm_ticket_xla_policy?).and_return(true)
      @account = account
      new_workspace = create_workspace(name: "XLA-TC-61811627-#{SecureRandom.hex(4)}")
      new_workspace.make_current
    end

    xla_row = Itil::EmailNotification.find_by(
      account_id: Account.current.id,
      workspace_id: new_workspace.display_id,
      notification_type: xla_breach_notification_type
    )
    expect(xla_row).to be_present, 'expected workspace seed to create TICKET_XLA_SCORE_BREACHED (Seeds::Workspace::Itsm::EmailNotifications)'

    list_row = agent_ticket_notifications_from_email_admin_list(new_workspace).find do |n|
      n.notification_type == xla_breach_notification_type
    end
    expect(list_row).to be_present, 'XLA breach notification should appear in Admin → Email Notifications (ticket) agent list'
    # UI list label: +I18n.t("itil.ticket.#{token}")+ (same as +expected_xla_breach_template_list_name+).
    expect(expected_xla_breach_template_list_name).to eq('XLA Breach Notification')
  end

  it 'TC-61811628 XLA Breach is omitted from the Admin list when itsm_ticket_xla is globally off (agent_and_requester_notification)',
     testID: 'TC-61811628' do
    new_workspace = nil
    make_account_current do |account|
      allow(account).to receive(:itsm_ticket_xla_policy?).and_return(true)
      @account = account
      new_workspace = create_workspace(name: "XLA-TC-61811628-#{SecureRandom.hex(4)}")
      new_workspace.make_current
    end
    xla_row = Itil::EmailNotification.find_by(
      account_id: Account.current.id,
      workspace_id: new_workspace.display_id,
      notification_type: xla_breach_notification_type
    )
    expect(xla_row).to be_present, 'expected workspace seed to create TICKET_XLA_SCORE_BREACHED (Seeds::Workspace::Itsm::EmailNotifications)'

    # +Email::NotificationHelper#agent_ignore_notifications+ (+lib/email/notification_helper.rb+) is applied via +agent_and_requester_notification+.
    expect(ticket_module_agent_notification_types_after_list_filter(new_workspace)).to include(xla_breach_notification_type)

    allow(Account.current).to receive(:itsm_ticket_xla_policy?).and_return(false)
    # Row may still exist in DB; the Admin ticket-module agent list no longer includes it.
    expect(ticket_module_agent_notification_types_after_list_filter(new_workspace)).not_to include(
      xla_breach_notification_type
    )
  end

  it 'TC-61822357 XLA breach is not in global (ws=1) notification settings: DB + agent list (agent_and_requester_notification)',
     testID: 'TC-61822357' do
    new_workspace = nil
    make_account_current do |account|
      allow(account).to receive(:itsm_ticket_xla_policy?).and_return(true)
      @account = account
      new_workspace = create_workspace(name: "XLA-TC-61822357-#{SecureRandom.hex(4)}")
      new_workspace.make_current
    end
    expect(
      Itil::EmailNotification.find_by(
        account_id: @account.id,
        workspace_id: new_workspace.display_id,
        notification_type: xla_breach_notification_type
      )
    ).to be_present, 'IT workspace should seed XLA breach (contrast with global)'

    global_ws_id = ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    expect(
      Itil::EmailNotification.find_by(
        account_id: @account.id,
        workspace_id: global_ws_id,
        notification_type: xla_breach_notification_type
      )
    ).to be_nil

    global_workspace = @account.workspaces.find_by!(display_id: global_ws_id)
    expect(
      agent_ticket_notifications_from_email_admin_list(global_workspace).map(&:notification_type)
    ).not_to include(xla_breach_notification_type)
  end

  # --- Primary workspace: policy + ticket per example, then scenario-specific steps ------------
  context 'XLA policy + v2 ticket (shared per-example setup; add cases under this context)' do
    # Sidekiq fake: jobs enqueue to the test queue; shared prepend drains +Escalation::EscalationWorker+ after ticket API calls.
    around(:each, :sidekiq_fake) do |example|
      Sidekiq::Testing.fake! { example.run }
    end

    before do
      allow(SlaNotifier).to receive(:send_email).and_call_original
    end

    # Policy payload: override in nested +context+.
    let(:xla_policy_name) { "XLA policy #{SecureRandom.hex(4)}" }
    let(:xla_action_data) { build_default_reopen_deduction_action_data }
    let(:xla_condition_data) { default_xla_condition_data }
    let(:xla_escalations) { xla_test_escalation_config(levels: xla_policy_escalation_levels) }
    # Extra attrs merged into v2 +create_ticket!+ (e.g. +responder_id+, +cc_emails+ for future cases).
    let(:ticket_create_extras) { {} }
    let(:default_ticket_create_attributes) do
      {
        subject: "XLA ticket #{SecureRandom.hex(4)}",
        description: 'Testing',
        email: agent.email,
        status: 2,
        source: 2,
        type: 'Incident',
        workspace_id: workspace_display_id
      }.merge(ticket_create_extras)
    end

    # One +let!+ so policy and ticket are always created after the +let+ hooks resolve (override in nested contexts first).
    let!(:integration_prereq_state) do
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      @xla_policy = create_xla_policy(
        full_xla_payload(
          name: xla_policy_name,
          condition_data: xla_condition_data,
          action_data: xla_action_data,
          escalations: xla_escalations
        ).merge(workspace_id: workspace_display_id)
      )
      ticket_row = create_ticket!(headers: api_headers, **default_ticket_create_attributes)
      @ticket_public_id = ticket_row['id'] || ticket_row['display_id']
    end

    attr_reader :xla_policy, :ticket_public_id

    # Close and reopen to apply reopen_rate deduction (and trigger XLA recompute + escalation as configured).
    def close_reopen_with_resolution_note!
      closed = ::Ticket::TicketField::TicketStatus::CLOSED
      open = ::Ticket::TicketField::TicketStatus::OPEN
      update_ticket(
        ticket_id: ticket_public_id,
        headers: api_headers,
        status: closed,
        resolution_notes: '<div>Closed for XLA integration test.</div>'
      )
      update_ticket(
        ticket_id: ticket_public_id,
        headers: api_headers,
        status: open
      )
    end

    # TC-61811615: one configured level; score starts at/above its threshold, then moves below it → breach email.
    # Aligns with +Escalation::Xla::Base#calculate_breached_levels+ (breach when +xla_score < rule['score']+ for that level).
    context 'TC-61811615: XLA breach notification on transition below level threshold' do
      let(:xla_policy_name) { "XLA TC-61811615 #{SecureRandom.hex(4)}" }
      # > 70 so 1st reopen (score 70) breaches; default helper level 60 would not.
      let(:xla_escalations) do
        { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
      end

      it 'triggers TICKET_XLA_SCORE_BREACHED email when XLA score transitions below the level threshold',
         :sidekiq_fake, testID: 'TC-61811615' do
        level_one_threshold = 80
        expect(integration_prereq_state).to be_present
        tkt = integration_ticket_for_display_id(ticket_public_id)
        baseline_score = ticket_xla_score(tkt)
        expect(baseline_score).to eq(100)
        expect(baseline_score).to be >= level_one_threshold

        close_reopen_with_resolution_note!

        after_score = ticket_xla_score(tkt)
        expect(after_score).to be < level_one_threshold

        expect(SlaNotifier).to have_received(:send_email).with(
          kind_of(Helpdesk::Ticket),
          anything,
          EmailNotification::TICKET_XLA_SCORE_BREACHED,
          ''
        )
      end
    end
  end
end
