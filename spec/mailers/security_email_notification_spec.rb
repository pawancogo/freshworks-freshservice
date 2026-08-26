# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SecurityEmailNotification, type: :mailer do
  before_all do
    @account.reload
  end

  before(:each) do
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
  end

  after(:each) do
    @mock_smtp.clear_mails
  end

  it 'should invokes agent_mail_api_key_enablement when the agent API key is enabled' do
    user = @account.technicians.first
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:agent_mail_api_key_enablement, user, { notification_type: EmailNotification::AGENT_API_KEY_ENABLED, portal_name: @account.portal_name })
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql [user.email]
    expect(delivered_mail.from).to eql [Freshservice::Support.email]
    expect(delivered_mail.subject).to eql "API key enabled in #{@account.portal_name}"
    mail_content = delivered_mail.body.to_json
    expect(mail_content).to include("API key for your account #{user.email} has been enabled. You can access it from your profile settings")
  end

  it 'should invokes agent_mail_api_key_enablement when the agent API key is disabled' do
    user = @account.technicians.first
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:agent_mail_api_key_enablement, user, { notification_type: EmailNotification::AGENT_API_KEY_DISABLED, portal_name: @account.portal_name })
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql [user.email]
    expect(delivered_mail.from).to eql [Freshservice::Support.email]
    expect(delivered_mail.subject).to eql "API key disabled in #{@account.portal_name}"
    mail_content = delivered_mail.body.to_json
    expect(mail_content).to include("API key for your account #{user.email} has been disabled. All subsequent API calls made with this API key will fail. To enable the API key, reach out to your administrator")
  end

  it 'should invokes agent_mail_api_key_enablement with invalid notification type' do
    user = @account.technicians.first
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:agent_mail_api_key_enablement, user, { notification_type: -1, portal_name: @account.portal_name })
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail).to eql nil
  end

  it 'should invokes fs support agent mail' do
    user = @account.technicians.first
    options = { account_name: @account.portal_name, domain_url: "#{@account.full_domain}/login/support" }
    subject = I18n.t('mailer_notifier.security_notification.support_agent_create.agent.subject', account_name:  @account.portal_name)
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:fs_support_agent_mail, user, subject, options)
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql [user.email]
    expect(delivered_mail.from).to eql [@account.default_email]
    expect(delivered_mail.subject).to eql subject
    mail_content = delivered_mail.body.to_json
    expect(mail_content).to include("You've been granted access to the #{@account.portal_name} account")
  end
end
