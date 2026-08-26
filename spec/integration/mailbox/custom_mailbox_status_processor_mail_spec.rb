# frozen_string_literal: true

require 'integration_spec_helper'
require 'sidekiq/testing'

# Mail assertions for CustomMailboxStatusProcessor (suspension_warning today;
# add sibling describe blocks for other statuses, e.g. failed, as needed).
RSpec.describe 'CustomMailboxStatusProcessor mail delivery', type: :worker do
  include EmailConfigsHelper
  include CustomMailboxProcessorMailHelper

  setup :activate_authlogic

  describe 'suspension_warning' do
    before do
      attach_mail_delivery_collector
      allow_any_instance_of(Account).to receive(:custom_mailbox_enhancements?).and_return(true)
    end

    after { detach_mail_delivery_collector }

    def run_processor(message)
      Sidekiq::Testing.inline! { SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message) }
    end

    let(:smtp_suspension_warning_subject) do
      'Action needed: Outbound email delivery may be suspended due to delivery failures'
    end

    def smtp_suspension_warning_description(mailbox_display, failure_count)
      "Your Freshservice mailbox account #{mailbox_display} has recorded <b>#{failure_count}</b> outbound email delivery failures. If these failures continue, your outbound email service will be automatically suspended when the count reaches 5,000."
    end

    # Mirrors CustomMailbox#get_mailbox_address for assertion stability (SMTP vs IMAP mailbox record).
    def suspension_warning_mailbox_display(email_config, protocol:)
      ec = email_config.reload
      if Account.current.custom_mailbox_enhancements?
        if ec.name.present?
          "<b>#{ec.name}</b>(#{ec.reply_email})"
        else
          ec.reply_email
        end
      elsif protocol == :smtp
        ec.smtp_mailbox.user_name
      else
        ec.imap_mailbox.user_name
      end
    end

    def expect_smtp_suspension_warning_headers!(mail)
      expect(mail.subject).to eq(smtp_suspension_warning_subject)
      expect(mail.from).to eq([Helpdesk::EMAIL[:from]])
      expected_to = Account.current.account_managers.map(&:email).uniq.sort
      expect(mail.to.sort).to eq(expected_to)
    end

    def expect_smtp_suspension_warning_body_greeting!(raw)
      expect(raw).to include('Dear Admin,')
    end

    def expect_smtp_suspension_warning_body_description!(raw, mailbox_display, failure_count)
      expect(raw).to include(smtp_suspension_warning_description(mailbox_display, failure_count))
    end

    def expect_smtp_suspension_warning_body_action_section!(raw)
      expect(raw).to include('<b>Take action now to avoid disruption:</b>')
      expect(raw).to include(
        '<ul><li>Check system logs for recurring errors.</li><li>Check with your mail service provider for connection issues or rate limits.</li><li>If your provider has a known outage, monitor it until it is resolved.</li></ul>'
      )
    end

    def expect_smtp_suspension_warning_body_links!(raw)
      expect(raw).to include('Link to Troubleshooting Guide')
      expect(raw).to include('Get Support')
      expect(raw).to include('https://support.freshservice.com/support/solutions')
      expect(raw).to include('https://support.freshservice.com/support/tickets/new')
      expect(raw).to include('target="_blank"')
      expect(raw).to include('rel="noopener noreferrer"')
    end

    def expect_smtp_suspension_warning_body_sign_off!(raw)
      expect(raw).to include('Regards,')
      expect(raw).to include('Freshservice support')
    end

    # Covers each logical segment of app/views/email_config_notifier/custom_mailbox_suspension_warning.html.erb
    def expect_smtp_suspension_warning_body!(mail, failure_count:, email_config:, protocol:)
      raw = mail.body.raw_source
      mailbox_display = suspension_warning_mailbox_display(email_config, protocol: protocol)
      expect_smtp_suspension_warning_body_greeting!(raw)
      expect_smtp_suspension_warning_body_description!(raw, mailbox_display, failure_count)
      expect_smtp_suspension_warning_body_action_section!(raw)
      expect_smtp_suspension_warning_body_links!(raw)
      expect_smtp_suspension_warning_body_sign_off!(raw)
    end

    def expect_delivered_smtp_suspension_warning_mail!(failure_count:, email_config:, protocol: :smtp)
      mail = mail_delivery_collector.mails.last
      expect(mail).to be_present
      expect_smtp_suspension_warning_headers!(mail)
      expect_smtp_suspension_warning_body!(mail, failure_count: failure_count, email_config: email_config, protocol: protocol)
    end

    shared_examples 'suspension_warning mail delivery' do
      # Classification: High | Type: Happy Path | Scenario: SMTP suspension_warning delivers one localized mail with correct subject, account managers as recipients, and full template body (failure_count in HTML body only)
      # Impact: Account managers are notified before mailbox suspension so they can fix configuration in both ITSM and MSP deployments
      it 'delivers suspension warning mail for SMTP (subject, recipients, template body, failure_count)' do
        email_config = create_custom_mailbox
        message = smtp_mailbox_failure_params(email_config)
        message[:status] = 'suspension_warning'
        message[:failure_count] = 2500

        run_processor(message)

        expect(mail_delivery_collector.mails.size).to eq(1)
        expect_delivered_smtp_suspension_warning_mail!(failure_count: 2500, email_config: email_config, protocol: :smtp)
      end

      # Classification: Medium | Type: Happy Path | Scenario: suspension_warning does not persist smtp_mailbox error_type unlike hard failure paths
      # Impact: Warning state stays distinct from persisted error classifications and avoids blocking retries incorrectly
      it 'does not persist error_type on smtp mailbox for suspension_warning' do
        email_config = create_custom_mailbox
        mailbox = email_config.reload.smtp_mailbox
        initial = mailbox.error_type
        message = smtp_mailbox_failure_params(email_config)
        message[:status] = 'suspension_warning'
        message[:failure_count] = 1

        allow(EmailConfigNotifier).to receive(:send_with_sidekiq)

        run_processor(message)

        expect(mailbox.reload.error_type).to eq(initial)
      end

      # Classification: High | Type: Happy Path | Scenario: IMAP-shaped payload with suspension_warning uses the same suspension warning template (subject without failure_count; body includes mailbox + count)
      # Impact: Incoming/custom-mailbox channels share consistent operator-facing warnings across protocols
      it 'delivers suspension warning for IMAP-shaped payload with correct subject for failure_count' do
        email_config = create_custom_mailbox
        message = imap_mailbox_failure_params(email_config)
        message[:status] = 'suspension_warning'
        message[:failure_count] = 1800

        run_processor(message)

        expect(mail_delivery_collector.mails.size).to eq(1)
        expect_delivered_smtp_suspension_warning_mail!(failure_count: 1800, email_config: email_config, protocol: :imap)
      end

      # Classification: Medium | Type: Edge Case | Scenario: internal_code not in KNOWN_ERROR_MAP still allows suspension_warning delivery (valid_internal_code? treats suspension_warning as always valid)
      # Impact: Unknown vendor codes do not suppress the last-chance warning email
      it 'delivers mail when internal_code is unmapped (valid_internal_code? via suspension_warning)' do
        email_config = create_custom_mailbox
        message = smtp_mailbox_failure_params(email_config)
        message[:status] = 'suspension_warning'
        message[:internal_code] = 'FW.CUST.OUT.5.999'
        message[:failure_count] = 100

        run_processor(message)

        expect(mail_delivery_collector.mails.size).to eq(1)
        expect_delivered_smtp_suspension_warning_mail!(failure_count: 100, email_config: email_config, protocol: :smtp)
      end

      # Classification: Medium | Type: Edge Case | Scenario: error message resembles SendAsDenied but status is suspension_warning so can_skip_event? does not suppress mail
      # Impact: Operators still get the suspension warning even when the payload would be skipped for ordinary failure events
      it 'still delivers when error message looks like SendAsDenied (can_skip_event? does not skip suspension_warning)' do
        email_config = create_custom_mailbox
        message = smtp_mailbox_failure_params(email_config)
        message[:status] = 'suspension_warning'
        message[:failure_count] = 500
        message[:error][:message] = "#{MailboxConstants::SEND_AS_DENIED_ERROR} not allowed"

        run_processor(message)

        expect(mail_delivery_collector.mails.size).to eq(1)
        expect_delivered_smtp_suspension_warning_mail!(failure_count: 500, email_config: email_config, protocol: :smtp)
      end

      # Classification: High | Type: Happy Path | Scenario: MS Graph INCOMING suspension_warning is handled via imap mailbox branch and sends the standard suspension warning mail
      # Impact: Graph-based mailboxes get the same escalation path as SMTP/IMAP in MSP and ITSM
      it 'delivers for MS Graph INCOMING suspension_warning via imap mailbox branch' do
        email_config = create_custom_mailbox
        message = imap_mailbox_failure_params(email_config).merge(
          protocol_type: MailboxConstants::MS_GRAPH_API,
          mail_type: 'INCOMING',
          internal_code: 'FW.CUST.GRAPH.5.001'
        )
        message[:status] = 'suspension_warning'
        message[:failure_count] = 2200

        run_processor(message)

        expect(mail_delivery_collector.mails.size).to eq(1)
        expect_delivered_smtp_suspension_warning_mail!(failure_count: 2200, email_config: email_config, protocol: :imap)
      end

      # Classification: Medium | Type: Edge Case | Scenario: custom_mailbox_enhancements? is false so valid_internal_code? short-circuits yet suspension_warning still delivers for IMAP payload
      # Impact: Accounts without enhancements still receive suspension warnings and are not silently dropped on internal_code checks
      it 'delivers IMAP suspension warning when custom_mailbox_enhancements? is false (valid_internal_code? short-circuit)' do
        allow_any_instance_of(Account).to receive(:custom_mailbox_enhancements?).and_return(false)
        email_config = create_custom_mailbox
        message = imap_mailbox_failure_params(email_config)
        message[:status] = 'suspension_warning'
        message[:failure_count] = 900

        run_processor(message)

        expect(mail_delivery_collector.mails.size).to eq(1)
        expect_delivered_smtp_suspension_warning_mail!(failure_count: 900, email_config: email_config, protocol: :imap)
      end
    end

    context 'when account mode is ITSM', account_mode: :itsm do
      before do
        @account = Account.itsm.first
        @account.make_current
        Workspace.primary_workspace&.make_current
      end

      include_examples 'suspension_warning mail delivery'
    end

    context 'when account mode is MSP', account_mode: :msp do
      before do
        global_ws = Workspace.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        global_ws&.make_current
      end

      include_examples 'suspension_warning mail delivery'
    end
  end
end
