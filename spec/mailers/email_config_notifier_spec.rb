# frozen_string_literal: true
require 'spec_helper'

RSpec.describe EmailConfigNotifier, type: :mailer do

  include EmailConfigsHelper
  include WorkspacesHelper
  include PortalVersionsHelpers

  before_all do
    @account.reload
    @account.technicians.first.make_current
  end

  before(:each) do
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
  end

  after(:each) do
    @mock_smtp.clear_mails
  end

  it 'should invoke activation instructions' do
    email_config = create_email_config({reply_email: Faker::Internet.email})
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:activation_instructions,  email_config)
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql [email_config.reply_email]
    expect(delivered_mail.from).to eql [AppConfig[:activation_email][Rails.env]].compact
    expect(delivered_mail.subject).to eql "Verify your mailbox added in Freshservice for #{@account.portal_name}"
    expect(delivered_mail.body.raw_source).to include("This email address has been added as your support email address in #{@account.portal_name}. Click the URL below to verify the email:")
    expect(delivered_mail.body.raw_source).to include("If this URL doesn't work, try pasting it in your browser.")
    expect(delivered_mail.body.raw_source).to include("If you don't have access to the Freshservice support portal, contact your Freshservice account admin.")
    expect(delivered_mail.body.raw_source).to include('If you continue to have problems, drop us an email')
  end

  it 'MSP account should invoke activation instructions based on portal', account_mode: :msp do
    email_config = create_email_config({reply_email: Faker::Internet.email})
    portal = create_child_portal
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:activation_instructions,  email_config, { portal: portal })
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql [email_config.reply_email]
    expect(delivered_mail.from).to eql [AppConfig[:activation_email][Rails.env]].compact
    expect(delivered_mail.subject).to eql "Verify your mailbox added in Freshservice for #{portal.portal_name}"
    expect(delivered_mail.body.raw_source).to include("This email address has been added as your support email address in #{email_config.account.portal_name}. Click the URL below to verify the email:")
    expect(delivered_mail.body.raw_source).to include("#{portal.url_protocol}://#{portal.host}")
  end

  it 'should invoke test email' do
    email_config = @account.email_configs.first
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:test_email,  email_config)
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql [email_config.reply_email]
    expect(delivered_mail.from).to eql [Helpdesk::EMAIL[:requester_from_address]]
    expect(delivered_mail.subject).to eql 'Woohoo.. Your Freshservice Test Mail'
    expect(delivered_mail.body.raw_source).to include("You've received the test mail you just sent out from Freshservice account.")
  end

  it 'should invoke test email for onboarding guide' do

    @ws = create_workspace
    @ws.make_current
    subject = I18n.t("user_onboarding.setup_email.sample_email_template.#{Workspace::TEMPLATE_TYPE_BY_ID[@ws.template_type]}.subject")
    email_body = I18n.t("user_onboarding.setup_email.sample_email_template.#{Workspace::TEMPLATE_TYPE_BY_ID[@ws.template_type]}.msg")
    email_config = @account.all_email_configs.last
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:test_email, email_config, subject, email_body)
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql [email_config.reply_email]
    expect(delivered_mail.from).to eql [Helpdesk::EMAIL[:requester_from_address]]
    expect(delivered_mail.subject).to eql subject
    expect(delivered_mail.body.raw_source).to include(email_body)
    @ws&.destroy

  end

  it 'should invoke custom mailbox error for imap' do
    to_emails = [Faker::Internet.email, Faker::Internet.email]
    email_mailbox = 'help@freshservice.com'
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:custom_mailbox_error, { to_emails: to_emails, email_mailbox: email_mailbox })
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql to_emails
    expect(delivered_mail.from).to eql [Helpdesk::EMAIL[:from]]
    expect(delivered_mail.subject).to eql I18n.t('custom_mailbox_admin_email_notifications.subject')
    expect(delivered_mail.body.raw_source).to include("Freshservice is unable to fetch emails from #{email_mailbox}. Please ensure that the mailbox is reachable and the configurations are correct")
  end

  it 'should invoke custom mailbox error for imap with custom_mailbox_enhancements feature' do
    Account.current.enable_custom_mailbox_enhancements!
    to_emails = [Faker::Internet.email, Faker::Internet.email]
    email_mailbox = 'help@freshservice.com'
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:custom_mailbox_error, { to_emails: to_emails, email_mailbox: email_mailbox, error_type_name: 'token_expired_or_revoked', is_imap: true})
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql to_emails
    expect(delivered_mail.from).to eql [Helpdesk::EMAIL[:from]]
    expect(delivered_mail.subject).to eql "#{I18n.t("js_translations.mailbox.common.email_subject_title")} - #{I18n.t("js_translations.mailbox.mailbox_errors.token_expired_or_revoked.modal_title")}"
    expect(delivered_mail.body.raw_source).to include("Your Freshservice custom mailbox #{email_mailbox} is unable to receive incoming emails due to '#{I18n.t("js_translations.mailbox.mailbox_errors.token_expired_or_revoked.modal_title")}'")
  ensure
    Account.current.clear_custom_mailbox_enhancements!
  end

  it 'should invoke custom mailbox error for smtp with custom_mailbox_enhancements feature' do
    Account.current.enable_custom_mailbox_enhancements!
    to_emails = [Faker::Internet.email, Faker::Internet.email]
    email_mailbox = 'help@freshservice.com'
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:custom_mailbox_error, { to_emails: to_emails, email_mailbox: email_mailbox, error_type_name: 'smtp_authentication_failure', is_imap: false})
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql to_emails
    expect(delivered_mail.from).to eql [Helpdesk::EMAIL[:from]]
    expect(delivered_mail.subject).to eql "#{I18n.t("js_translations.mailbox.common.email_subject_title")} - #{I18n.t("js_translations.mailbox.mailbox_errors.smtp_authentication_failure.modal_title")}"
    expect(delivered_mail.body.raw_source).to include("Your Freshservice custom mailbox #{email_mailbox} is unable to send outgoing emails due to '#{I18n.t("js_translations.mailbox.mailbox_errors.smtp_authentication_failure.modal_title")}'")
  ensure
    Account.current.clear_custom_mailbox_enhancements!
  end

  it 'should invoke custom mailbox error for MS Graph incoming (ms_graph_incoming_authentication_failure)' do
    Account.current.enable_custom_mailbox_enhancements!
    to_emails = [Faker::Internet.email]
    email_mailbox = 'graph-incoming@example.com'
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:custom_mailbox_error, {
        to_emails: to_emails,
        email_mailbox: email_mailbox,
        error_type_name: 'ms_graph_incoming_authentication_failure',
        is_imap: true
      })
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql to_emails
    expect(delivered_mail.subject).to eq "#{I18n.t("js_translations.mailbox.common.email_subject_title")} - #{I18n.t("js_translations.mailbox.mailbox_errors.ms_graph_incoming_authentication_failure.modal_title")}"
    expect(delivered_mail.body.raw_source).to include(I18n.t('js_translations.mailbox.mailbox_errors.ms_graph_incoming_authentication_failure.description', mailbox_name: email_mailbox))
  ensure
    Account.current.clear_custom_mailbox_enhancements!
  end

  it 'should invoke custom mailbox error for MS Graph outgoing (ms_graph_outgoing_authentication_failure)' do
    Account.current.enable_custom_mailbox_enhancements!
    to_emails = [Faker::Internet.email]
    email_mailbox = 'graph-outgoing@example.com'
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:custom_mailbox_error, {
        to_emails: to_emails,
        email_mailbox: email_mailbox,
        error_type_name: 'ms_graph_outgoing_authentication_failure',
        is_imap: false
      })
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql to_emails
    expect(delivered_mail.subject).to eq "#{I18n.t("js_translations.mailbox.common.email_subject_title")} - #{I18n.t("js_translations.mailbox.mailbox_errors.ms_graph_outgoing_authentication_failure.modal_title")}"
    expect(delivered_mail.body.raw_source).to include(I18n.t('js_translations.mailbox.mailbox_errors.ms_graph_outgoing_authentication_failure.description', mailbox_name: email_mailbox))
  ensure
    Account.current.clear_custom_mailbox_enhancements!
  end

  it 'sends custom mailbox suspension warning with subject, greeting, body, links, and sign-off' do
    to_emails = [Faker::Internet.email]
    email_mailbox = '<b>Support Desk</b>(support@example.com)'
    failure_count = 2500
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:custom_mailbox_error, {
        to_emails: to_emails,
        email_mailbox: email_mailbox,
        failure_count: failure_count,
        warning_notification: true
      })
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eq(to_emails)
    expect(delivered_mail.from).to eq([Helpdesk::EMAIL[:from]])
    expect(delivered_mail.subject).to eq(
      'Action needed: Outbound email delivery may be suspended due to delivery failures'
    )
    raw = delivered_mail.body.raw_source
    expect(raw).to include('Dear Admin,')
    expect(raw).to include(
      "Your Freshservice mailbox account #{email_mailbox} has recorded <b>#{failure_count}</b> outbound email delivery failures. If these failures continue, your outbound email service will be automatically suspended when the count reaches 5,000."
    )
    expect(raw).to include('<b>Take action now to avoid disruption:</b>')
    expect(raw).to include(
      '<ul><li>Check system logs for recurring errors.</li><li>Check with your mail service provider for connection issues or rate limits.</li><li>If your provider has a known outage, monitor it until it is resolved.</li></ul>'
    )
    expect(raw).to include('Link to Troubleshooting Guide')
    expect(raw).to include('Get Support')
    expect(raw).to include('https://support.freshservice.com/support/solutions')
    expect(raw).to include('https://support.freshservice.com/support/tickets/new')
    expect(raw).to include('target="_blank"')
    expect(raw).to include('rel="noopener noreferrer"')
    expect(raw).to include('Regards,')
    expect(raw).to include('Freshservice support')
  end
end
