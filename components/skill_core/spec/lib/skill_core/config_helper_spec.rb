# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SkillCore::ConfigHelper, type: :module do
  include UsersHelper

  describe '.send_email_notifications_to_admins' do
    let(:account) { @account }
    let(:changes) do
      {
        'config' => [
          { eligible: false, is_computation_done: false },
          { eligible: true, is_computation_done: true }
        ]
      }
    end

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::SKILL_ROUTING_MIGRATED_ACCOUNT_IDS, account.id).and_return(false)
      allow(Rails.logger).to receive(:info)
      allow(Rails.logger).to receive(:error)
    end

    context 'when account is in migrated accounts list' do
      before do
        # Ensure the account ID is in the migrated list
        allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::SKILL_ROUTING_MIGRATED_ACCOUNT_IDS, account.id).and_return(true)
        # Make sure Account.current returns the same account
        allow(Account).to receive(:current).and_return(account)
      end

      it 'logs info message and returns early' do
        expect(Rails.logger).to receive(:info).with("[SkillRouting] - #{account.id} is migrated account so cant send email notification").and_return(true)
        expect(SkillCore::ConfigHelper).not_to receive(:send_email_to_admins)

        SkillCore::ConfigHelper.send_email_notifications_to_admins(changes)
      end
    end

    context 'when account is not in migrated accounts list' do
      before do
        allow(SkillCore::ConfigHelper).to receive(:send_email_to_admins)
      end

      it 'extracts config changes and processes notification rules' do
        expect(SkillCore::ConfigHelper).to receive(:extract_config_changes).with(changes).and_call_original

        SkillCore::ConfigHelper.send_email_notifications_to_admins(changes)
      end

      context 'when eligible field changes from false to true' do
        let(:changes) do
          {
            'config' => [
              { eligible: false, is_computation_done: false },
              { eligible: true, is_computation_done: false }
            ]
          }
        end

        it 'sends skill_routing_eligible email notification' do
          expect(SkillCore::ConfigHelper).to receive(:send_email_to_admins).with(:skill_routing_eligible)

          SkillCore::ConfigHelper.send_email_notifications_to_admins(changes)
        end
      end

      context 'when is_computation_done field changes from false to true' do
        let(:changes) do
          {
            'config' => [
              { eligible: true, is_computation_done: false },
              { eligible: true, is_computation_done: true }
            ]
          }
        end

        it 'sends skill_routing_computation_complete email notification' do
          expect(SkillCore::ConfigHelper).to receive(:send_email_to_admins).with(:skill_routing_computation_complete)

          SkillCore::ConfigHelper.send_email_notifications_to_admins(changes)
        end
      end

      context 'when both fields change from false to true' do
        it 'sends both email notifications' do
          expect(SkillCore::ConfigHelper).to receive(:send_email_to_admins).with(:skill_routing_eligible)
          expect(SkillCore::ConfigHelper).to receive(:send_email_to_admins).with(:skill_routing_computation_complete)

          SkillCore::ConfigHelper.send_email_notifications_to_admins(changes)
        end
      end

      context 'when fields do not change from false to true' do
        let(:changes) do
          {
            'config' => [
              { eligible: true, is_computation_done: true },
              { eligible: false, is_computation_done: false }
            ]
          }
        end

        it 'does not send any email notifications' do
          expect(SkillCore::ConfigHelper).not_to receive(:send_email_to_admins)

          SkillCore::ConfigHelper.send_email_notifications_to_admins(changes)
        end
      end

      context 'when an error occurs' do
        before do
          allow(SkillCore::ConfigHelper).to receive(:extract_config_changes).and_raise(StandardError.new('Test error'))
        end

        it 'logs the error with account information' do
          expect(Rails.logger).to receive(:error).with("[SkillRouting]: Error sending email notifications for account #{account.id}: StandardError - Test error")

          SkillCore::ConfigHelper.send_email_notifications_to_admins(changes)
        end
      end
    end
  end

  describe '.extract_config_changes' do
    let(:changes) do
      {
        'config' => [
          { 'enabled' => false },
          { 'enabled' => true }
        ]
      }
    end

    it 'extracts and converts config changes to indifferent access' do
      old_config, new_config = SkillCore::ConfigHelper.extract_config_changes(changes)

      expect(old_config).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(new_config).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(old_config[:enabled]).to be false
      expect(new_config[:enabled]).to be true
    end

    context 'when config is nil' do
      let(:changes) do
        {
          'config' => [
            nil,
            { 'enabled' => true }
          ]
        }
      end

      it 'handles nil config gracefully' do
        old_config, new_config = SkillCore::ConfigHelper.extract_config_changes(changes)

        expect(old_config).to be_a(ActiveSupport::HashWithIndifferentAccess)
        expect(new_config).to be_a(ActiveSupport::HashWithIndifferentAccess)
        expect(old_config).to be_empty
        expect(new_config[:enabled]).to be true
      end
    end
  end

  describe '.send_email_to_admins' do
    let(:account) { @account }
    let(:admin1) { create_admin_user(@account) }
    let(:admin2) { create_admin_user(@account) }
    let(:mailer_method) { :skill_routing_eligible }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:account_managers).and_return([admin1, admin2])
      allow(SkillCore::Mailer::SkillRoutingMailer).to receive(:send_with_sidekiq)
    end

    it 'gets admin emails from account managers' do
      expect(account).to receive(:account_managers).and_return([admin1, admin2])

      SkillCore::ConfigHelper.send(:send_email_to_admins, mailer_method)
    end

    it 'sends emails in batches of 30' do
      # Create 31 admins to test batching
      admin_emails = (1..31).map { |i| "admin#{i}@example.com" }
      admins = admin_emails.map { |email| double('Agent', email: email) }
      allow(account).to receive(:account_managers).and_return(admins)

      expect(SkillCore::Mailer::SkillRoutingMailer).to receive(:send_with_sidekiq).with(mailer_method, admin_emails[0..29])
      expect(SkillCore::Mailer::SkillRoutingMailer).to receive(:send_with_sidekiq).with(mailer_method, admin_emails[30..30])

      SkillCore::ConfigHelper.send(:send_email_to_admins, mailer_method)
    end

    it 'calls SkillRoutingMailer.send_with_sidekiq for each batch' do
      # Use the actual admin emails from the created users
      admin_emails = [admin1.email, admin2.email]
      expect(SkillCore::Mailer::SkillRoutingMailer).to receive(:send_with_sidekiq).with(mailer_method, admin_emails)

      SkillCore::ConfigHelper.send(:send_email_to_admins, mailer_method)
    end
  end

  describe '.schedule_computation_delay_notification' do
    let(:account) { @account }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(Rails.logger).to receive(:info)
      allow(Rails.logger).to receive(:error)
      allow(SkillCore::SkillComputationDelayWorker).to receive(:perform_in)
    end

    context 'when skill migration is completed' do
      let(:changes) do
        {
          'config' => [
            { is_migration_done: false },
            { is_migration_done: true }
          ]
        }
      end

      it 'logs info message' do
        expect(Rails.logger).to receive(:info).with("[SkillRouting] Scheduling computation delay check for account #{account.id} in 48 hours")
        SkillCore::ConfigHelper.schedule_computation_delay_notification(changes)
      end

      it 'schedules SkillComputationDelayWorker to run in 48 hours' do
        expect(SkillCore::SkillComputationDelayWorker).to receive(:perform_in).with(48.hours, account_id: account.id)
        SkillCore::ConfigHelper.schedule_computation_delay_notification(changes)
      end
    end

    context 'when skill migration is not completed' do
      let(:changes) do
        {
          'config' => [
            { is_migration_done: false },
            { is_migration_done: false }
          ]
        }
      end

      it 'does not schedule worker' do
        expect(SkillCore::SkillComputationDelayWorker).not_to receive(:perform_in)
        SkillCore::ConfigHelper.schedule_computation_delay_notification(changes)
      end

      it 'does not log info message' do
        expect(Rails.logger).not_to receive(:info)
        SkillCore::ConfigHelper.schedule_computation_delay_notification(changes)
      end
    end

    context 'when migration was already done' do
      let(:changes) do
        {
          'config' => [
            { is_migration_done: true },
            { is_migration_done: true }
          ]
        }
      end

      it 'does not schedule worker' do
        expect(SkillCore::SkillComputationDelayWorker).not_to receive(:perform_in)
        SkillCore::ConfigHelper.schedule_computation_delay_notification(changes)
      end
    end

    context 'when config changes is blank' do
      let(:changes) { { 'config' => nil } }

      it 'does not schedule worker' do
        expect(SkillCore::SkillComputationDelayWorker).not_to receive(:perform_in)
        SkillCore::ConfigHelper.schedule_computation_delay_notification(changes)
      end
    end

    context 'when an error occurs' do
      let(:changes) do
        {
          'config' => [
            { is_migration_done: false },
            { is_migration_done: true }
          ]
        }
      end

      before do
        allow(SkillCore::SkillComputationDelayWorker).to receive(:perform_in).and_raise(StandardError.new('Test error'))
      end

      it 'logs the error with account information' do
        expect(Rails.logger).to receive(:error).with("[SkillRouting]: Error scheduling computation delay check for account #{account.id}: StandardError - Test error")
        SkillCore::ConfigHelper.schedule_computation_delay_notification(changes)
      end
    end
  end

  describe '.skill_migration_completed?' do
    context 'when migration status changes from false to true' do
      let(:changes) do
        {
          'config' => [
            { is_migration_done: false },
            { is_migration_done: true }
          ]
        }
      end

      it 'returns true' do
        result = SkillCore::ConfigHelper.send(:skill_migration_completed?, changes)
        expect(result).to be_truthy
      end
    end

    context 'when migration status remains false' do
      let(:changes) do
        {
          'config' => [
            { is_migration_done: false },
            { is_migration_done: false }
          ]
        }
      end

      it 'returns false' do
        result = SkillCore::ConfigHelper.send(:skill_migration_completed?, changes)
        expect(result).to be_falsey
      end
    end

    context 'when migration status remains true' do
      let(:changes) do
        {
          'config' => [
            { is_migration_done: true },
            { is_migration_done: true }
          ]
        }
      end

      it 'returns false' do
        result = SkillCore::ConfigHelper.send(:skill_migration_completed?, changes)
        expect(result).to be_falsey
      end
    end

    context 'when config is blank' do
      let(:changes) { { 'config' => nil } }

      it 'returns nil' do
        result = SkillCore::ConfigHelper.send(:skill_migration_completed?, changes)
        expect(result).to be_nil
      end
    end

    context 'when config is an empty array' do
      let(:changes) { { 'config' => [] } }

      it 'handles it gracefully' do
        result = SkillCore::ConfigHelper.send(:skill_migration_completed?, changes)
        expect(result).to be_falsey
      end
    end
  end
end
