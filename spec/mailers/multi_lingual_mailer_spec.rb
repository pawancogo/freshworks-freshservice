# frozen_string_literal: true
require 'spec_helper'

RSpec.describe MultiLingualMailer, type: :mailer do
  include EmailConfigsHelper

  before_all do
    @account.reload
    @user = @account.agents.first
    @language = 'French'
  end

  before(:each) do
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
  end

  after(:each) do
    @mock_smtp.clear_mails
  end

  describe '#send_mail' do

    it 'should send download mail' do
      options = { type: :download, user: @user, language: @language, url: 'https://example.com/download' }
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_mail, options)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.to).to eql([@user.email])
      expect(delivered_mail.subject).to eql(I18n.t('multi_lingual.email.download.subject'))
      mail_content = delivered_mail.body.to_json
      expect(mail_content).to include('https://example.com/download')
    ensure
      @mock_smtp.clear_mails
    end

    it 'should send download mail with custom mailbox header when custom mail box configured' do
      test_email_config = create_email_config
      smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: test_email_config.id, account_id: @account.id)
      test_email_config.smtp_mailbox = smtp_mailbox
      test_email_config.save
      allow(Account.current).to receive(:primary_email_config).and_return(test_email_config)
      options = { type: :download, user: @user, language: @language, url: 'https://example.com/download' }
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_mail, options)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.header['X-SEND-VIA-CUSTOM-SMTP'].value).to eql(test_email_config.id.to_s)
      expect(delivered_mail.to).to eql([@user.email])
      expect(delivered_mail.subject).to eql(I18n.t('multi_lingual.email.download.subject'))
      mail_content = delivered_mail.body.to_json
      expect(mail_content).to include('https://example.com/download')
    ensure
      @mock_smtp.clear_mails
    end

    it 'should send upload mail' do
      options = { type: :upload, user: @user, language: @language }
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_mail, options)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.to).to eql([@user.email])
      expect(delivered_mail.subject).to eql(I18n.t('multi_lingual.email.upload.subject', language: @language))
    ensure
      @mock_smtp.clear_mails
    end

    it 'should send upload failure mail' do
      file_path = Rails.root.join('spec/fixtures/files/multi_lingual/failed_strings.csv')
      subject = I18n.t('multi_lingual.email.failure.failure_subject')
      options = { type: :upload_failure, user: @user, language: @language, file_path: file_path, subject: subject }
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_mail, options)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.to).to eql([@user.email])
      expect(delivered_mail.subject).to eql(subject)
    ensure
      @mock_smtp.clear_mails
    end

    it 'should not send mail when type is invalid' do
      options = { type: :invalid, user: @user, language: @language }
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_mail, options)
      end
      delivered_mails = @mock_smtp.delivered_mails
      expect(delivered_mails).to be_empty
    ensure
      @mock_smtp.clear_mails
    end

  end
end
