# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Trial::AddonMailer, type: :mailer do

  describe '#send_email_to_business_agents' do

    let(:subscription_billing_id) { Trial::Constants::BUSINESS_AGENT }

    before(:each) do
      @mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
      allow_any_instance_of(Account).to receive(:organisation).and_return(@account)
    end

    before_all do
      add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['business_agent'])
    end

    after(:each) do
      @mock_smtp.clear_mails
    end

    it 'should send activation email to account admins' do
      args = {email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:activated].to_sym, addon_id: subscription_billing_id}
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_notification, args, Trial::AddonEmailConstants::SEND_EMAIL_TO_ADMIN)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to eq(Trial::AddonEmailConstants::ADMIN_TEMPLATE[subscription_billing_id][args[:email_action]][:subject])
      expect(delivered_mail.to.join(',')).to eql(@account.account_managers.map(&:email).join(','))
    end

    it 'should send activation email to support' do
      args = {email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:activated].to_sym, addon_id: subscription_billing_id}
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_notification, args, Trial::AddonEmailConstants::SEND_EMAIL_TO_SUPPORT_TEAM)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to eq(Trial::AddonEmailConstants::SUPPORT_TEMPLATE[subscription_billing_id][args[:email_action]][:subject].call(@account))
      expect(delivered_mail.from).to eql(['explore.plan@freshservice.com'])
    end

    it 'should send cancelled email to account admins' do
      args = {email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:cancelled].to_sym, addon_id: subscription_billing_id}
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_notification, args, Trial::AddonEmailConstants::SEND_EMAIL_TO_ADMIN)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to eq(Trial::AddonEmailConstants::ADMIN_TEMPLATE[subscription_billing_id][args[:email_action]][:subject])
      expect(delivered_mail.to.join(',')).to eql(@account.account_managers.map(&:email).join(','))
    end

    it 'should send cancelled email to business agents' do
      args = {email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:cancelled].to_sym, addon_id: subscription_billing_id, business_agents: @account.full_time_business_agents}
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_notification, args, Trial::AddonEmailConstants::SEND_EMAIL_TO_BUSINESS_AGENTS)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to eq(Trial::AddonEmailConstants::BUSINESS_AGENTS_TEMPLATE[subscription_billing_id][args[:email_action]][:subject])
      expect(delivered_mail.to).to eql(@account.full_time_business_agents.map(&:email))
    end

    it 'should send expiry email to account admins' do
      args = {email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:expired].to_sym, addon_id: subscription_billing_id}
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_notification, args, Trial::AddonEmailConstants::SEND_EMAIL_TO_ADMIN)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to eq(Trial::AddonEmailConstants::ADMIN_TEMPLATE[subscription_billing_id][args[:email_action]][:subject])
      expect(delivered_mail.to.join(',')).to eql(@account.account_managers.map(&:email).join(','))
    end

    it 'should send expiry email to business agents' do
      args = {email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:expired].to_sym, addon_id: subscription_billing_id, business_agents: @account.full_time_business_agents}
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_notification, args, Trial::AddonEmailConstants::SEND_EMAIL_TO_BUSINESS_AGENTS)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to eq(Trial::AddonEmailConstants::BUSINESS_AGENTS_TEMPLATE[subscription_billing_id][args[:email_action]][:subject])
      expect(delivered_mail.to).to eql(@account.full_time_business_agents.map(&:email))
    end

    it 'should send expiry email to support team' do
      args = {email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:expired].to_sym, addon_id: subscription_billing_id}
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_notification, args, Trial::AddonEmailConstants::SEND_EMAIL_TO_SUPPORT_TEAM)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to eq(Trial::AddonEmailConstants::SUPPORT_TEMPLATE[subscription_billing_id][args[:email_action]][:subject].call(@account))
      expect(delivered_mail.from).to eql(['explore.plan@freshservice.com'])
    end

    it 'should send trial expiring email to account admins' do
      args = {email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:expiring].to_sym, addon_id: subscription_billing_id}
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_notification, args, Trial::AddonEmailConstants::SEND_EMAIL_TO_ADMIN)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to eq(Trial::AddonEmailConstants::ADMIN_TEMPLATE[subscription_billing_id][args[:email_action]][:subject])
      expect(delivered_mail.to.join(',')).to eql(@account.account_managers.map(&:email).join(','))
    end

    it 'should send contact support email to support team' do
      args = {addon_id: subscription_billing_id, email_action: Trial::AddonEmailConstants::CONTACT_SUPPORT.to_sym}
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_notification, args, Trial::AddonEmailConstants::ACTION_HANDLERS[subscription_billing_id][:contact_support])
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to eq(Trial::AddonEmailConstants::SUPPORT_TEMPLATE[subscription_billing_id][args[:email_action]][:subject].call(@account))
      expect(delivered_mail.from).to eql(['explore.plan@freshservice.com'])
    end
  end
end
