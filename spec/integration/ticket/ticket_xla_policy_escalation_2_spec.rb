# frozen_string_literal: true

# Manual XLA breach integration part 1 (split for CI ~120s file threshold): thresholds, mail capture,
# templates, preferences. Part 2: ticket_xla_policy_escalation_3_spec.rb. SLA live score (TC-61811624):
# ticket_xla_policy_escalation_4_spec.rb.
# Shared: ticket_xla_policy_escalation_spec_shared.rb + ticket_xla_policy_escalation_manual_shared_context.rb.

require_relative 'ticket_xla_policy_escalation_spec_shared'
require_relative 'ticket_xla_policy_escalation_manual_shared_context'

RSpec.describe 'Ticket XLA policy + escalation — manual breach thresholds & templates (request)', type: :request do
  include_context 'ticket XLA policy escalation integration base'
  include_context 'ticket XLA manual breach example helpers'

  # Full control in each example (no parent +let! :integration_prereq_state+): policy edits mid-flow, multi-step.
  # Breach = current XLA score *strictly less than* the level +score+ in escalation config (+Escalation::Xla::Base#calculate_breached_levels+).
  # With +xla_integration_reopen_rate_deductions+ (1st reopen 70, 2nd 50), pick thresholds to match (e.g. 50 then raise to 80, 80 for first-only breach, 55 after policy change).
  context 'XLA breach (manual policy + ticket per example)' do
    it 'TC-61811505 Verify notification and escalation services immediately adopt revised thresholds and recipients', testID: 'TC-61811505' do
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      pol = create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811505 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: {
            '1' => { 'score' => 50, 'agents_id' => [agent.id], 'ag_list' => [] }
          }
        ).merge(workspace_id: workspace_display_id)
      )
      ticket_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61811505 #{SecureRandom.hex(4)}",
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
      s1 = ticket_xla_score(t)
      expect(s1).to eq(70)
      expect(xla_mails).not_to include(EmailNotification::TICKET_XLA_SCORE_BREACHED)

      # Start threshold 50: 70 is not a breach. Raise to 55 so 2nd reopen (50) is newly below level-1.
      pol.reload.escalation.update!(
        escalation_config: { '1' => { 'score' => 55, 'agents_id' => [agent.id], 'ag_list' => [] } }
      )
      manual_close_reopen!(public_id)
      s2 = ticket_xla_score(t)
      expect(s2).to eq(50)
      expect(s2).to be < 55
      expect(xla_mails).to include(EmailNotification::TICKET_XLA_SCORE_BREACHED)
    end

    it 'TC-61811616 Verify email is sent only once per XLA threshold crossing for a single ticket', testID: 'TC-61811616' do
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811616 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
        ).merge(workspace_id: workspace_display_id)
      )
      ticket_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61811616 #{SecureRandom.hex(4)}",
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
      expect(ticket_xla_score(t)).to eq(70)
      expect(xla_mails.size).to eq(1)

      manual_close_reopen!(public_id)
      expect(ticket_xla_score(t)).to eq(50)
      expect(xla_mails.size).to eq(1)
    end

    it 'TC-61811632 Verify notification triggers only on true XLA threshold crossing and not on repeated oscillation around breach threshold', testID: 'TC-61811632' do
      # One level-1 (80); first close+reopen → breach. Further close+reopens stay below 80 but +xla_escalation_level+ is set — no extra mails.
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811632 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
        ).merge(workspace_id: workspace_display_id)
      )
      ticket_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61811632 #{SecureRandom.hex(4)}",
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
      expect(xla_mails.size).to eq(1)

      manual_close_reopen!(public_id)
      expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to be < 80
      expect(xla_mails.size).to eq(1)
    end

    it 'TC-61811653 when SlaNotifier.send_email raises, XLA escalation is logged and the run completes without crashing',
       testID: 'TC-61811653' do
      # +SlaNotifier.send_email+ only rescues +Net::SMTPFatalError+; other failures bubble to
      # +Escalation::Xla::Base#send_escalation_email+ (rescues +StandardError+, logs, continues; +persist_escalation_state+ still runs).
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811653 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
        ).merge(workspace_id: workspace_display_id)
      )
      ticket_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61811653 #{SecureRandom.hex(4)}",
        description: 'Testing',
        email: agent.email,
        status: 2,
        source: 2,
        type: 'Incident',
        workspace_id: workspace_display_id
      )
      public_id = ticket_row['id'] || ticket_row['display_id']

      allow(SlaNotifier).to receive(:send_email).and_raise(
        RuntimeError, 'email notification service temporarily unavailable (integration stub)'
      )
      allow(Rails.logger).to receive(:error).and_call_original

      t = integration_ticket_for_display_id(public_id)
      expect(ticket_xla_score(t)).to eq(100)
      expect { manual_close_reopen!(public_id) }.not_to raise_error

      expect(Rails.logger).to have_received(:error).with(
        satisfy do |msg|
          msg.to_s.include?('[Escalation] XLA send_escalation_email failed') &&
            msg.to_s.include?('RuntimeError') &&
            msg.to_s.include?('email notification service temporarily unavailable (integration stub)')
        end
      )

      expect(ticket_xla_score(t)).to eq(70)
      expect(t.reload.xla_detail&.xla_escalation_level).to eq(1)
    end

    it 'TC-61811617 Verify default email subject renders as seeded "XLA breach: Ticket #{{ticket.id}} needs attention"', testID: 'TC-61811617' do
      # Intercept +SlaNotifier#escalation+ via +#xla_capture_escalation_params+ (no SMTP):
      # +SlaNotifier.send_email+ builds +params+ then calls +escalation+; stub captures :subject (Liquid-rendered) without :test deliveries.
      captured = xla_capture_escalation_params
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811617 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
        ).merge(workspace_id: workspace_display_id)
      )
      ticket_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61811617 #{SecureRandom.hex(4)}",
        description: 'Testing',
        email: agent.email,
        status: 2,
        source: 2,
        type: 'Incident',
        workspace_id: workspace_display_id
      )
      public_id = ticket_row['id'] || ticket_row['display_id']
      t = integration_ticket_for_display_id(public_id)
      expect(ticket_xla_score(t)).to eq(100)
      manual_close_reopen!(public_id)
      expect(ticket_xla_score(t)).to eq(70)

      breach_params = captured.find { |p| p[:notification_type] == EmailNotification::TICKET_XLA_SCORE_BREACHED }
      expect(breach_params).to be_present
      # Default seed (+Seeds::Workspace::Itsm::EmailNotifications.xla_score_breached_notification_row+);
      # Liquid +ticket.id+ maps to +Ticket::TicketDrop#id+ i.e. +Helpdesk::Ticket#human_display_id+.
      expected = "XLA breach: Ticket ##{t.human_display_id} needs attention"
      expect(breach_params[:subject]).to eq(expected)
      expect(breach_params[:subject].to_s).not_to include('{{ticket.id}}')
    end

    it 'TC-61811618 Verify all dynamic variables in the email body render correctly with actual ticket data', testID: 'TC-61811618' do
      # Default agent template (+Seeds::Workspace::Itsm::EmailNotifications.xla_score_breached_notification_row+);
      # capture :subject and :email_body via +#xla_capture_escalation_params+.
      ticket_subject = "TC-61811618 #{SecureRandom.hex(4)}"
      captured = xla_capture_escalation_params
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811618 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
        ).merge(workspace_id: workspace_display_id)
      )
      ticket_row = create_ticket!(
        headers: api_headers,
        subject: ticket_subject,
        description: 'Testing',
        email: agent.email,
        status: 2,
        source: 2,
        type: 'Incident',
        workspace_id: workspace_display_id,
        responder_id: agent.id
      )
      public_id = ticket_row['id'] || ticket_row['display_id']
      t = integration_ticket_for_display_id(public_id)
      expect(ticket_xla_score(t)).to eq(100)
      manual_close_reopen!(public_id)
      expect(ticket_xla_score(t)).to eq(70)

      breach_params = captured.find { |p| p[:notification_type] == EmailNotification::TICKET_XLA_SCORE_BREACHED }
      expect(breach_params).to be_present

      expected_subj = "XLA breach: Ticket ##{t.human_display_id} needs attention"
      expect(breach_params[:subject]).to eq(expected_subj)

      # Body: no raw Liquid tags; assert template variables that we control in this example (+Seeds+ default body).
      html = breach_params[:email_body].to_s
      expect(html).not_to include('{{')
      expect(html).to include(t.human_display_id.to_s)
      expect(html).to include('70')
      expect(html).to include(ticket_subject)
      expect(html).to include(t.requester.email)
      expect(html).to include(t.responder.name)
      xla_status = ticket_xla_status_for_expect(t)
      expect(html).to include(xla_status) if xla_status.present?
    end

    it 'TC-61811679 Validate multilingual email notifications (XLA breach uses agent fr dynamic template, not default en)',
       testID: 'TC-61811679' do
      @integration_account.make_current
      Workspace.primary_workspace&.make_current
      @integration_account.features.dynamic_content.create unless @integration_account.features_included?(:dynamic_content)

      aas = @integration_account.account_additional_settings
      previous_supported = @integration_account.reload.supported_languages
      aas[:supported_languages] = %w[en fr]
      aas.save!
      @integration_account.clear_account_additional_settings_from_cache
      fr_recipient = agent
      previous_agent_language = fr_recipient.language
      fr_recipient.update!(language: 'fr')
      fr_token = SecureRandom.hex(3)
      french_subject = "French subject TC61811679 #{fr_token}"
      french_desc = "French description TC61811679 #{fr_token}"
      dtm = nil

      begin
        captured = xla_capture_escalation_params

        en_notif = ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
        dtm = en_notif.dynamic_notification_templates.create!(
          account_id: @integration_account.id,
          email_notification_id: en_notif.id,
          language: DynamicNotificationTemplate::LANGUAGE_MAP[:fr],
          category: DynamicNotificationTemplate::CATEGORIES[:agent],
          subject: french_subject,
          description: french_desc,
          active: true
        )

        create_xla_policy(
          full_xla_payload(
            name: "XLA TC-61811679 #{SecureRandom.hex(4)}",
            condition_data: default_xla_condition_data,
            action_data: build_default_reopen_deduction_action_data,
            escalations: { '1' => { 'score' => 80, 'agents_id' => [fr_recipient.id], 'ag_list' => [] } }
          ).merge(workspace_id: workspace_display_id)
        )
        ticket_row = create_ticket!(
          headers: api_headers,
          subject: "TC-61811679 #{SecureRandom.hex(4)}",
          description: 'Testing',
          email: fr_recipient.email,
          status: 2,
          source: 2,
          type: 'Incident',
          workspace_id: workspace_display_id
        )
        public_id = ticket_row['id'] || ticket_row['display_id']
        t = integration_ticket_for_display_id(public_id)
        expect(ticket_xla_score(t)).to eq(100)
        manual_close_reopen!(public_id)
        expect(ticket_xla_score(t)).to eq(70)

        breach = captured.find { |p| p[:notification_type] == EmailNotification::TICKET_XLA_SCORE_BREACHED }
        expect(breach).to be_present
        # Default +Seeds+ EN subject is "XLA breach: Ticket #{{ticket.id}} needs attention"; dynamic agent :fr must win (+EmailNotification#get_agent_template+ + +get_dynamic_template+).
        expect(breach[:subject].to_s).to include(french_subject)
        expect(breach[:subject].to_s).not_to include('XLA breach: Ticket #')
        expect(breach[:email_body].to_s).to include('French description TC61811679')
        expect(breach[:email_body].to_s).to include(fr_token)
      ensure
        @integration_account.make_current
        Workspace.primary_workspace&.make_current
        dtm&.destroy
        aas[:supported_languages] = previous_supported
        aas.save!
        @integration_account.clear_account_additional_settings_from_cache
        fr_recipient.update!(language: previous_agent_language)
      end
    end

    it 'TC-61811625 Verify notification respects workspace-level notification preferences', testID: 'TC-61811625' do
      en = ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      en.update!(agent_notification: false)

      begin
        xla_mails = []
        allow(SlaNotifier).to receive(:send_email).and_wrap_original do |m, ticket, users, ntype, extra|
          xla_mails << ntype if ntype == EmailNotification::TICKET_XLA_SCORE_BREACHED
          m.call(ticket, users, ntype, extra)
        end

        create_xla_policy(
          full_xla_payload(
            name: "XLA TC-61811625 #{SecureRandom.hex(4)}",
            condition_data: default_xla_condition_data,
            action_data: build_default_reopen_deduction_action_data,
            escalations: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
          ).merge(workspace_id: workspace_display_id)
        )
        ticket_row = create_ticket!(
          headers: api_headers,
          subject: "TC-61811625 #{SecureRandom.hex(4)}",
          description: 'Testing',
          email: agent.email,
          status: 2,
          source: 2,
          type: 'Incident',
          workspace_id: workspace_display_id
        )
        public_id = ticket_row['id'] || ticket_row['display_id']

        expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(100)
        manual_close_reopen!(public_id)
        expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(70)

        # +Itil::EmailNotification#agent_notification+ false for breach row → no +TICKET_XLA_SCORE_BREACHED+ (TC-61811634 same flow).
        expect(xla_mails).to be_empty
      ensure
        en.update!(agent_notification: true)
      end
    end

    it 'TC-61811634 Verify notification is not sent when XLA Breach Notification template is disabled', testID: 'TC-61811634' do
      en = ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      en.update!(agent_notification: false)

      begin
        xla_mails = []
        allow(SlaNotifier).to receive(:send_email).and_wrap_original do |m, ticket, users, ntype, extra|
          xla_mails << ntype if ntype == EmailNotification::TICKET_XLA_SCORE_BREACHED
          m.call(ticket, users, ntype, extra)
        end

        create_xla_policy(
          full_xla_payload(
            name: "XLA TC-61811634 #{SecureRandom.hex(4)}",
            condition_data: default_xla_condition_data,
            action_data: build_default_reopen_deduction_action_data,
            escalations: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
          ).merge(workspace_id: workspace_display_id)
        )
        ticket_row = create_ticket!(
          headers: api_headers,
          subject: "TC-61811634 #{SecureRandom.hex(4)}",
          description: 'Testing',
          email: agent.email,
          status: 2,
          source: 2,
          type: 'Incident',
          workspace_id: workspace_display_id
        )
        public_id = ticket_row['id'] || ticket_row['display_id']

        expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(100)
        manual_close_reopen!(public_id)
        expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(70)

        expect(xla_mails).to be_empty
      ensure
        en.update!(agent_notification: true)
      end
    end

    it 'TC-61811638 Verify XLA breach notification behavior when multiple tickets breach the XLA threshold simultaneously', testID: 'TC-61811638' do
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811638 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
        ).merge(workspace_id: workspace_display_id)
      )

      xla_mails = []
      allow(SlaNotifier).to receive(:send_email).and_wrap_original do |m, ticket, users, ntype, extra|
        xla_mails << ntype if ntype == EmailNotification::TICKET_XLA_SCORE_BREACHED
        m.call(ticket, users, ntype, extra)
      end

      public_ids = Array.new(2) do |i|
        row = create_ticket!(
          headers: api_headers,
          subject: "TC-61811638-#{i} #{SecureRandom.hex(3)}",
          description: 'Testing',
          email: agent.email,
          status: 2,
          source: 2,
          type: 'Incident',
          workspace_id: workspace_display_id
        )
        row['id'] || row['display_id']
      end

      public_ids.each do |public_id|
        expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(100)
        manual_close_reopen!(public_id)
        expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(70)
      end

      expect(xla_mails).to all(eq(EmailNotification::TICKET_XLA_SCORE_BREACHED))
      expect(xla_mails.size).to eq(2)
    end

    it 'TC-61811640 Verify XLA breach notification content when the assigned agent field is empty at the time of notification', testID: 'TC-61811640' do
      captured = xla_capture_escalation_params
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811640 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
        ).merge(workspace_id: workspace_display_id)
      )
      ticket_subject = "TC-61811640 #{SecureRandom.hex(4)}"
      ticket_row = create_ticket!(
        headers: api_headers,
        subject: ticket_subject,
        description: 'Testing',
        email: agent.email,
        status: 2,
        source: 2,
        type: 'Incident',
        workspace_id: workspace_display_id
        # +responder_id+ omitted: unassigned at notify time; seed body uses +{{ ticket.responder.name }}+.
      )
      public_id = ticket_row['id'] || ticket_row['display_id']
      t = integration_ticket_for_display_id(public_id)
      expect(t.responder_id).to be_blank

      expect(ticket_xla_score(t)).to eq(100)
      expect { manual_close_reopen!(public_id) }.not_to raise_error
      expect(ticket_xla_score(t)).to eq(70)

      breach = captured.find { |p| p[:notification_type] == EmailNotification::TICKET_XLA_SCORE_BREACHED }
      expect(breach).to be_present
      expected_subj = "XLA breach: Ticket ##{t.human_display_id} needs attention"
      expect(breach[:subject]).to eq(expected_subj)

      html = breach[:email_body].to_s
      expect(html).not_to include('{{')
      expect(html).to include(t.human_display_id.to_s, '70', ticket_subject, t.requester.email)
    end

    it 'TC-61811639 Verify behavior when XLA threshold configuration is modified while a ticket is being evaluated for breach', testID: 'TC-61811639' do
      # Start level-1 50: close keeps score 100 (no breach). Raise to 80 before first reopen: reopen → 70 and breach (70 < 80).
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      pol = create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811639 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: { '1' => { 'score' => 50, 'agents_id' => [agent.id], 'ag_list' => [] } }
        ).merge(workspace_id: workspace_display_id)
      )
      ticket_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61811639 #{SecureRandom.hex(4)}",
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
      close_ticket_only!(public_id)
      expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(100)
      expect(xla_mails).to be_empty

      pol.reload.escalation.update!(
        escalation_config: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
      )

      reopen_ticket_only!(public_id)
      expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(70)
      expect(xla_mails).to include(EmailNotification::TICKET_XLA_SCORE_BREACHED)
    end

    it 'TC-61811643 Verify XLA breach notification when ticket transitions from non-breach to breach state after being reopened', testID: 'TC-61811643' do
      # 1st reopen 70 (not < 55); 2nd reopen 50 (< 55) → notification on the breach transition only.
      ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      create_xla_policy(
        full_xla_payload(
          name: "XLA TC-61811643 #{SecureRandom.hex(4)}",
          condition_data: default_xla_condition_data,
          action_data: build_default_reopen_deduction_action_data,
          escalations: { '1' => { 'score' => 55, 'agents_id' => [agent.id], 'ag_list' => [] } }
        ).merge(workspace_id: workspace_display_id)
      )
      ticket_row = create_ticket!(
        headers: api_headers,
        subject: "TC-61811643 #{SecureRandom.hex(4)}",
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

      manual_close_reopen!(public_id)
      expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(50)
      expect(xla_mails).to include(EmailNotification::TICKET_XLA_SCORE_BREACHED)
    end

    it 'TC-61811644 Verify email subject field accepts and correctly saves special characters in the template', testID: 'TC-61811644' do
      en = ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      previous_subj = en.agent_subject_template
      special_subj = 'XLA !@#$%<> & check – #{{ticket.id}}'
      en.update!(agent_subject_template: special_subj)
      begin
        captured = xla_capture_escalation_params
        create_xla_policy(
          full_xla_payload(
            name: "XLA TC-61811644 #{SecureRandom.hex(4)}",
            condition_data: default_xla_condition_data,
            action_data: build_default_reopen_deduction_action_data,
            escalations: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
          ).merge(workspace_id: workspace_display_id)
        )
        ticket_row = create_ticket!(
          headers: api_headers,
          subject: "TC-61811644 #{SecureRandom.hex(4)}",
          description: 'Testing',
          email: agent.email,
          status: 2,
          source: 2,
          type: 'Incident',
          workspace_id: workspace_display_id
        )
        public_id = ticket_row['id'] || ticket_row['display_id']
        t = integration_ticket_for_display_id(public_id)

        expect(ticket_xla_score(t)).to eq(100)
        manual_close_reopen!(public_id)
        expect(ticket_xla_score(t)).to eq(70)

        breach_params = captured.find { |p| p[:notification_type] == EmailNotification::TICKET_XLA_SCORE_BREACHED }
        expect(breach_params).to be_present
        subj = breach_params[:subject].to_s
        expect(subj).to include('!', '@', '#', '$', '%', '<', '>', '&')
        expect(subj).to include(t.human_display_id)
        expect(subj).not_to include('{{ticket.id}}')
      ensure
        en.update!(agent_subject_template: previous_subj)
      end
    end

    it 'TC-61811645 Verify email body field accepts and renders HTML formatting in the template', testID: 'TC-61811645' do
      en = ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      previous_body = en.agent_template
      html_template = <<~'HTML'.squish
        <p style="margin:0;">Hi,</p><br>
        <p style="margin:0;">Ticket #{{ticket.id}} has <b>breached its XLA threshold.</b></p><br>
        <p style="margin:0;"><u><i><b>Current XLA Score: {{ticket.xla_score}}</b></i></u><br>
        <b>XLA Status: {{ticket.xla_status}}</b></p><br>
        <p style="margin:0;">Ticket Details:</p><br>
        <p style="margin:0;">
        <img id="cursor" width="0" height="0" rel="cursor" src="data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==" style="display: none;">
        Subject - {{ticket.subject}}<br>Requestor - {{ticket.requester.email}}<br>Assigned To - {{ticket.agent.name}}<br>Due By (SLA) - {{ticket.due_by_hrs}}
        </p><br>
        <p style="margin:0;">This is an automated escalation notification from {{service_desk_name}}.</p><br>
        <p style="margin:0;">View Ticket:<br>{{ticket.url}}</p><br>
        <p style="margin:0;">Mobile Access:<br>{{mobile_url}}</p>
      HTML
      en.update!(agent_template: html_template)
      begin
        captured = xla_capture_escalation_params
        create_xla_policy(
          full_xla_payload(
            name: "XLA TC-61811645 #{SecureRandom.hex(4)}",
            condition_data: default_xla_condition_data,
            action_data: build_default_reopen_deduction_action_data,
            escalations: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
          ).merge(workspace_id: workspace_display_id)
        )
        ticket_row = create_ticket!(
          headers: api_headers,
          subject: "TC-61811645 #{SecureRandom.hex(4)}",
          description: 'Testing',
          email: agent.email,
          status: 2,
          source: 2,
          type: 'Incident',
          workspace_id: workspace_display_id,
          responder_id: agent.id
        )
        public_id = ticket_row['id'] || ticket_row['display_id']

        expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(100)
        manual_close_reopen!(public_id)
        expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(70)

        breach_params = captured.find { |p| p[:notification_type] == EmailNotification::TICKET_XLA_SCORE_BREACHED }
        expect(breach_params).to be_present
        html = breach_params[:email_body].to_s
        expect(html).to include('<p style="margin:0;">', '<b>breached its XLA', '<u><i><b>', '<b>XLA Status:', 'display: none', 'data:image/gif;base64', 'Subject - ', 'View Ticket', 'Mobile Access')
        expect(html).not_to include('{{ticket.id}}')
      ensure
        en.update!(agent_template: previous_body)
      end
    end

    it 'TC-61811646 Verify template variable placeholders with incorrect syntax do not break the template rendering', testID: 'TC-61811646' do
      # Malformed but parseable Liquid: literal braces, unknown root/ticket keys (empty); +SlaNotifier+ must still send breach mail.
      en = ensure_xla_breach_email_notification_for_workspace!(workspace_id: workspace_display_id)
      previous_subj = en.agent_subject_template
      previous_body = en.agent_template
      ticket_subject = "TC-61811646 bad-liquid-test #{SecureRandom.hex(4)}"
      en.update!(
        agent_subject_template: 'XLA {not-liquid} {{ not_a_real_binding_key_zz1 }} – {{ ticket.subject }}',
        agent_template: <<~'HTML'.squish
          <p>{ single brace, not a tag }</p>
          <p>Unknown: {{ this_placeholder_does_not_exist_abc99 }}</p>
          <p>Invalid ticket path (empty): {{ ticket.completely_nonexistent_liquid_name_xyz }}</p>
          <p>Valid: {{ ticket.subject }}</p>
        HTML
      )
      begin
        captured = xla_capture_escalation_params
        create_xla_policy(
          full_xla_payload(
            name: "XLA TC-61811646 #{SecureRandom.hex(4)}",
            condition_data: default_xla_condition_data,
            action_data: build_default_reopen_deduction_action_data,
            escalations: { '1' => { 'score' => 80, 'agents_id' => [agent.id], 'ag_list' => [] } }
          ).merge(workspace_id: workspace_display_id)
        )
        ticket_row = create_ticket!(
          headers: api_headers,
          subject: ticket_subject,
          description: 'Testing',
          email: agent.email,
          status: 2,
          source: 2,
          type: 'Incident',
          workspace_id: workspace_display_id
        )
        public_id = ticket_row['id'] || ticket_row['display_id']
        expect { manual_close_reopen!(public_id) }.not_to raise_error
        expect(ticket_xla_score(integration_ticket_for_display_id(public_id))).to eq(70)
        params = captured.find { |p| p[:notification_type] == EmailNotification::TICKET_XLA_SCORE_BREACHED }
        expect(params).to be_present
        expect(params[:email_body].to_s).to include('Valid:')
        expect(params[:email_body].to_s).to include(ticket_subject)
        expect(params[:subject].to_s).to include('{not-liquid}', 'TC-61811646')
      ensure
        en.update!(agent_subject_template: previous_subj, agent_template: previous_body)
      end
    end
  end
end
