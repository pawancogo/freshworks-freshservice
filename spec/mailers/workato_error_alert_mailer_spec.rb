# frozen_string_literal: true
require 'spec_helper'

RSpec.describe WorkatoErrorAlertMailer, type: :mailer do
  include EmailConfigsHelper

  before_all do
    @account.reload
    @user = @account.agents.first
  end

  before(:each) do
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
  end

  after(:each) do
    @mock_smtp.clear_mails
  end

  let(:valid_options) do
    {
      account_id: @account.id,
      recipe_name: 'Test Recipe',
      recipe_id: 12,
      error_message: 'Test Error Message',
      job_id: 123,
      email_info: {
        send_error_alert: true,
        users: ['test@example.com']
      }
    }
  end

  describe '#send_error_alert' do
    it 'should send error alert email with correct headers and content' do
      Sidekiq::Testing.inline! do
        mail = described_class.send_error_alert(valid_options)
        mail.deliver_now
      end

      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.to).to eq(['test@example.com'])
      expect(delivered_mail.subject).to eq(
        I18n.t('workato.email.error_alert.subject',
               recipe_name: valid_options[:recipe_name],
               recipe_id: valid_options[:recipe_id])
      )
      expect(delivered_mail['Auto-Submitted'].value).to eq('auto-generated')
      expect(delivered_mail['X-Auto-Response-Suppress'].value).to eq('DR, RN, OOF, AutoReply')
      expect(delivered_mail.body.encoded).to include(valid_options[:error_message])
    ensure
      @mock_smtp.clear_mails
    end

    it 'should send error alert with custom mailbox header when custom mail box configured' do
      test_email_config = create_email_config
      smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: test_email_config.id, account_id: @account.id)
      test_email_config.smtp_mailbox = smtp_mailbox
      test_email_config.save
      allow(Account.current).to receive(:primary_email_config).and_return(test_email_config)

      Sidekiq::Testing.inline! do
        mail = described_class.send_error_alert(valid_options)
        mail.deliver_now
      end

      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.header['X-SEND-VIA-CUSTOM-SMTP'].value).to eq(test_email_config.id.to_s)
      expect(delivered_mail.to).to eq(['test@example.com'])
      expect(delivered_mail.body.encoded).to include(valid_options[:error_message])
    ensure
      @mock_smtp.clear_mails
    end

    it 'should include dashboard url in the email body' do
      Sidekiq::Testing.inline! do
        mail = described_class.send_error_alert(valid_options)
        mail.deliver_now
      end

      delivered_mail = @mock_smtp.delivered_mails.first
      expected_url = "#{Account.current.full_url}/ws/#{Workspace.primary_workspace_display_id}/a/admin/devops_tools"
      expect(delivered_mail.body.encoded).to include(expected_url)
    ensure
      @mock_smtp.clear_mails
    end
  end
end
