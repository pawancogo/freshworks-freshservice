# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/communication/spec/helpers/communication/communication_helper.rb')
require Rails.root.join('components/communication/spec/helpers/communication/communication_channel_helper.rb')

RSpec.describe Communication::EmailNotifier, type: :mailer do
  include CommunicationHelper
  include CommunicationChannelHelper
  include AttachmentHelper

  let(:account) do
    @account.make_current
  end

  let(:communication) do
    create_communication(account, object_id: account.tickets.last.display_id)
  end

  let(:communication_channel) do
    create_communication_channel(account, communication)
  end

  let(:email_headers) do
    {
      'Auto-Submitted': 'auto-generated',
      'Message-ID': "<#{Mail.random_tag}.#{::Socket.gethostname}@notification.freshgenie.com>",
      'Reply-to': account.primary_email_config.random_noreply_email,
      'X-FD-Communication-Id': communication.id,
      body: communication.message, # Used only for testing purpose. Code will not use body in headers
      from: communication.sender_email,
      sent_on: Time.now.utc,
      subject: communication.subject
    }
  end

  let(:to_emails) do
    [Faker::Internet.email, Faker::Internet.email]
  end

  before(:each) do
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
  end

  context 'send communication' do
    it 'should send email', communications: true do
      described_class.send_communication(communication, email_headers, to_emails).deliver_custom
      email_communication = @mock_smtp.delivered_mails.first
      cust_headers = JSON.parse(email_communication.header['X-CUSTOM-PARAMS'].value)['unique_args']
      expect(cust_headers['email_type']).to eq('Communication Notification')
      expect(email_communication.to).to eq(to_emails)
      expect(email_communication.from.first).to eq(email_headers[:from])
      expect(email_communication.subject).to eq(email_headers[:subject])
      expect(email_communication.body.raw_source).to eq(email_headers[:body])
      expect(email_headers[:'Reply-to']).to match(/#{email_communication.reply_to.first}/)
      expect(email_communication.header['X-SOURCE'].value).to eq('EMAIL')
      expect(email_communication.header['X-EMAIL-TYPE'].value).to eq(EmailHelper::NOTIFICATION)
    ensure
      @mock_smtp.clear_mails
    end
  end

  context 'preview' do
    it 'should render passed email properties', communications: true do
      described_class.send_preview(communication, email_headers, to_emails).deliver_custom
      email_communication = @mock_smtp.delivered_mails.first
      cust_headers = JSON.parse(email_communication.header['X-CUSTOM-PARAMS'].value)['unique_args']
      expect(cust_headers['email_type']).to eq('Communication Notification')
      expect(email_communication.to).to eq(to_emails)
      expect(email_communication.from.first).to eq(email_headers[:from])
      expect(email_communication.subject).to eq(email_headers[:subject])
      expect(email_communication.body.raw_source).to eq(email_headers[:body])
      expect(email_headers[:'Reply-to']).to match(/#{email_communication.reply_to.first}/)
      expect(email_communication.header['X-SOURCE'].value).to eq('EMAIL')
      expect(email_communication.header['X-EMAIL-TYPE'].value).to eq(EmailHelper::NOTIFICATION)
    ensure
      @mock_smtp.clear_mails
    end
  end
end
