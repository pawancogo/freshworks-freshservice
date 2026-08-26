# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Marketplace::MarketplaceAppMailer, type: :mailer do
  include EmailHelper

  before(:each) do
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
  end

  after(:each) do
    @mock_smtp.clear_mails
  end

  describe '#send_marketplace_app_email' do
    it 'sends an email to account admins' do
      params = {
        to_role: 'account_admins',
        subject: 'Test Subject',
        body: '<p>Test Body</p>',
        app_name: 'sharepoint_document'
      }
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_marketplace_app_email, params)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      to_emails = Account.current.admin_task_agents.pluck(:email)
      expect(delivered_mail.to).to eql(to_emails)
      expect(delivered_mail.subject).to eql(params[:subject])
      expect(delivered_mail.body.encoded).to include(params[:body])
    end

    it 'sends an email to other users' do
      params = {
        to: [Faker::Internet.email, Faker::Internet.email],
        subject: 'Test Subject',
        body: '<p>Test Body</p>',
        app_name: 'sharepoint_document'
      }
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_marketplace_app_email, params)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.to).to eql(params[:to])
      expect(delivered_mail.subject).to eql(params[:subject])
      expect(delivered_mail.body.encoded).to include(params[:body])
    end
  end
end
