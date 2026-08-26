# frozen_string_literal: true
require 'spec_helper'

RSpec.describe CustomMailer, type: :mailer do

  before(:each) do
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
  end

  after(:each) do
    @mock_smtp.clear_mails
  end

  it 'should invoke post' do
    args = {
      to: Faker::Internet.email,
      from: Faker::Internet.email,
      cc: Faker::Internet.email,
      subject: Faker::Lorem.words(number: 10).join(' '),
      content: Faker::Lorem.words(number: 10).join(' '),
      attachments: ['spec/fixtures/files/attachment.txt'],
      csvs: {'acc_info.csv' => 'account_id, account_name'}
    }
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:post,  args)
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql([args[:to]])
    expect(delivered_mail.from).to eql([args[:from]])
    expect(delivered_mail.subject).to eql(args[:subject])
    expect(delivered_mail.body.encoded).to include(args[:content])
  end

  it 'should invoke send_support_email_for_freshplug_alternatives' do
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:send_support_email_for_freshplug_alternatives, @account, @agent)
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql([AppConfig['freshplug_alternatives_support_email']['to_email']].compact)
    expect(delivered_mail.from).to eql([AppConfig['freshplug_alternatives_support_email']['from_email']])
    expect(delivered_mail.subject).to eql("#{Freshservice::Support.support_name} Feedback: Help with Freshplug alternatives")
  end

  it 'should invoke send_support_email_for_httpssl_alternatives' do
    Sidekiq::Testing.inline! do
      described_class.send_with_sidekiq(:send_support_email_for_httpssl_alternatives, @account, @agent)
    end
    delivered_mail = @mock_smtp.delivered_mails.first
    expect(delivered_mail.to).to eql([AppConfig['httpssl_migration_support_email']['to_email']].compact)
    expect(delivered_mail.from).to eql([AppConfig['httpssl_migration_support_email']['from_email']])
    expect(delivered_mail.subject).to eql("#{Freshservice::Support.support_name} Feedback: Help with HTTP SSL migration")
  end
end
