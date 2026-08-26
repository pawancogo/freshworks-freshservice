# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SkillCore::Mailer::SkillRoutingMailer, type: :mailer do
  let(:account) { @account }
  let(:email_list) { ['admin1@example.com', 'admin2@example.com'] }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:default_friendly_email).and_return('support@freshgenie.com')
    # Set ActionMailer to test mode to prevent actual email delivery
    ActionMailer::Base.delivery_method = :test
    ActionMailer::Base.perform_deliveries = false
  end

  describe '#skill_routing_eligible' do
    let(:mail) { described_class.skill_routing_eligible(email_list) }

    it 'calls set_email_config' do
      expect_any_instance_of(described_class).to receive(:set_email_config)
      mail.message # Access the message to trigger method calls without delivery
    end

    it 'sets the correct email headers' do
      message = mail.message
      expect(message.subject).to eq("You'll soon be able to use Skills in your ticket assignment policies")
      expect(message.to).to eq(email_list)
      expect(message.from).to eq([account.default_friendly_email])
      expect(message['Reply-to'].value).to eq('')
      expect(message['Auto-Submitted'].value).to eq('auto-generated')
      expect(message['X-Auto-Response-Suppress'].value).to eq('DR, RN, OOF, AutoReply')
    end

    it 'calls make_header with correct parameters' do
      expect_any_instance_of(described_class).to receive(:make_header).with("Skill Routing Eligible Notification", account.id).and_return({})
      mail.message
    end

    it 'returns ActionMailer::MessageDelivery object' do
      expect(mail).to be_a(ActionMailer::MessageDelivery)
    end

    it 'creates message with HTML content' do
      message = mail.message
      expect(message.content_type).to include('text/html')
    end
  end

  describe '#skill_routing_computation_complete' do
    let(:mail) { described_class.skill_routing_computation_complete(email_list) }

    it 'calls set_email_config' do
      expect_any_instance_of(described_class).to receive(:set_email_config)
      mail.message
    end

    it 'sets the correct email headers' do
      message = mail.message
      expect(message.subject).to eq("Good news! Start using Skills in your ticket assignment policies.")
      expect(message.to).to eq(email_list)
      expect(message.from).to eq([account.default_friendly_email])
      expect(message['Reply-to'].value).to eq('')
      expect(message['Auto-Submitted'].value).to eq('auto-generated')
      expect(message['X-Auto-Response-Suppress'].value).to eq('DR, RN, OOF, AutoReply')
    end

    it 'calls make_header with correct parameters' do
      expect_any_instance_of(described_class).to receive(:make_header).with("Skill Routing Computation Complete Notification", account.id).and_return({})
      mail.message
    end

    it 'returns ActionMailer::MessageDelivery object' do
      expect(mail).to be_a(ActionMailer::MessageDelivery)
    end

    it 'creates message with HTML content' do
      message = mail.message
      expect(message.content_type).to include('text/html')
    end
  end

  describe '#computation_delay_notification' do
    let(:account_id) { account.id }
    let(:mail) { described_class.computation_delay_notification(email_list, account_id) }

    it 'calls set_email_config' do
      expect_any_instance_of(described_class).to receive(:set_email_config)
      mail.message
    end

    it 'sets the correct email headers' do
      message = mail.message
      expect(message.subject).to eq("For account_id #{account_id} computation is still set to false post 48 hours of migration")
      expect(message.to).to eq(email_list)
      expect(message.from).to eq([account.default_friendly_email])
      expect(message['Reply-to'].value).to eq('')
      expect(message['Auto-Submitted'].value).to eq('auto-generated')
      expect(message['X-Auto-Response-Suppress'].value).to eq('DR, RN, OOF, AutoReply')
    end

    it 'calls make_header with correct parameters' do
      expect_any_instance_of(described_class).to receive(:make_header).with("Skill Routing Computation Delay Notification", account_id).and_return({})
      mail.message
    end

    it 'returns ActionMailer::MessageDelivery object' do
      expect(mail).to be_a(ActionMailer::MessageDelivery)
    end

    it 'creates message with HTML content' do
      message = mail.message
      expect(message.content_type).to include('text/html')
    end

    context 'with different account_id' do
      let(:account_id) { 12345 }

      it 'uses the provided account_id in subject and headers' do
        message = mail.message
        expect(message.subject).to include("account_id #{account_id}")
      end
    end
  end

  describe 'email configuration' do
    it 'uses email_font layout' do
      expect(described_class._layout).to eq('email_font')
    end

    it 'includes EmailHelper module' do
      expect(described_class.included_modules).to include(EmailHelper)
    end
  end
end
