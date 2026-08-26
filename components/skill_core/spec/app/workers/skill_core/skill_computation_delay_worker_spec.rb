# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe SkillCore::SkillComputationDelayWorker, type: :worker do
  setup :activate_authlogic

  let(:worker) { described_class.new }
  let(:account) { @account }
  let(:account_id) { account.id }
  let(:job_args) { { 'account_id' => account_id } }

  before do
    login_admin
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
  end

  describe '#perform' do
    context 'when computation is incomplete after 48 hours' do
      before do
        allow(FreddyConfigs).to receive(:agent_skills_config).and_return({
          is_migration_done: true,
          is_computation_done: false
        })
        allow(SkillCore::Mailer::SkillRoutingMailer).to receive(:send_with_sidekiq)
      end

      it 'deep_symbolizes job_args and extracts account_id' do
        # This is tested implicitly through the worker execution
        worker.perform(job_args)
        expect(job_args.keys).to include(:account_id)
      end

      it 'checks skill config for migration and computation status' do
        expect(FreddyConfigs).to receive(:agent_skills_config).and_return({
          is_migration_done: true,
          is_computation_done: false
        })
        worker.perform(job_args)
      end

      it 'logs information about sending notification emails' do
        expect(Rails.logger).to receive(:info).with("[SkillComputationDelayWorker] Computation incomplete after 48 hours for account #{account_id}. Sending notification emails.")
        worker.perform(job_args)
      end

      it 'sends delay notification emails' do
        expect(SkillCore::Mailer::SkillRoutingMailer).to receive(:send_with_sidekiq).with(
          :computation_delay_notification,
          described_class::TEAM_EMAIL_ADDRESSES,
          account_id
        )
        worker.perform(job_args)
      end

      it 'calls around_admin_shard_of with account_id' do
        # The worker should work within the account's shard
        expect(worker).to receive(:around_admin_shard_of).with(account_id).and_call_original
        worker.perform(job_args)
      end
    end

    context 'when computation is already complete' do
      before do
        allow(FreddyConfigs).to receive(:agent_skills_config).and_return({
          is_migration_done: true,
          is_computation_done: true
        })
        allow(SkillCore::Mailer::SkillRoutingMailer).to receive(:send_with_sidekiq)
      end

      it 'logs information that computation is already done' do
        expect(Rails.logger).to receive(:info).with("[SkillComputationDelayWorker] Computation already completed for account #{account_id}. No notification needed.")
        worker.perform(job_args)
      end

      it 'does not send notification emails' do
        expect(SkillCore::Mailer::SkillRoutingMailer).not_to receive(:send_with_sidekiq)
        worker.perform(job_args)
      end
    end

    context 'when migration is not done' do
      before do
        allow(FreddyConfigs).to receive(:agent_skills_config).and_return({
          is_migration_done: false,
          is_computation_done: false
        })
        allow(SkillCore::Mailer::SkillRoutingMailer).to receive(:send_with_sidekiq)
      end

      it 'logs information that computation is already done' do
        expect(Rails.logger).to receive(:info).with("[SkillComputationDelayWorker] Computation already completed for account #{account_id}. No notification needed.")
        worker.perform(job_args)
      end

      it 'does not send notification emails' do
        expect(SkillCore::Mailer::SkillRoutingMailer).not_to receive(:send_with_sidekiq)
        worker.perform(job_args)
      end
    end

    context 'when an error occurs' do
      let(:error_message) { 'Test error' }

      before do
        allow(FreddyConfigs).to receive(:agent_skills_config).and_raise(StandardError.new(error_message))
      end

      it 'logs the error with account information' do
        expect(Rails.logger).to receive(:error).with("[SkillComputationDelayWorker] Exception for account #{account_id}: #{error_message}")
        expect { worker.perform(job_args) }.to raise_error(StandardError, error_message)
      end

      it 'raises the exception after logging' do
        expect { worker.perform(job_args) }.to raise_error(StandardError, error_message)
      end
    end

    context 'with symbolized keys in job_args' do
      let(:symbolized_job_args) { { account_id: account_id } }

      before do
        allow(FreddyConfigs).to receive(:agent_skills_config).and_return({
          is_migration_done: true,
          is_computation_done: false
        })
        allow(SkillCore::Mailer::SkillRoutingMailer).to receive(:send_with_sidekiq)
      end

      it 'handles symbolized keys correctly' do
        expect { worker.perform(symbolized_job_args) }.not_to raise_error
      end
    end
  end

  describe 'TEAM_EMAIL_ADDRESSES constant' do
    it 'contains expected team member emails' do
      expect(described_class::TEAM_EMAIL_ADDRESSES).to include('amala.ray@freshworks.com')
      expect(described_class::TEAM_EMAIL_ADDRESSES).to include('naval.kishorebarthwal@freshworks.com')
      expect(described_class::TEAM_EMAIL_ADDRESSES).to include('balaji.saravanan1@freshworks.com')
      expect(described_class::TEAM_EMAIL_ADDRESSES).to include('himanshu.negi@freshworks.com')
    end

    it 'has exactly 4 email addresses' do
      expect(described_class::TEAM_EMAIL_ADDRESSES.length).to eq(4)
    end
  end

  describe 'private methods' do
    describe '#check_and_notify_computation_delay' do
      before do
        allow(SkillCore::Mailer::SkillRoutingMailer).to receive(:send_with_sidekiq)
      end

      context 'when migration done but computation not done' do
        before do
          allow(FreddyConfigs).to receive(:agent_skills_config).and_return({
            is_migration_done: true,
            is_computation_done: false
          })
        end

        it 'sends notification' do
          expect(SkillCore::Mailer::SkillRoutingMailer).to receive(:send_with_sidekiq)
          worker.send(:check_and_notify_computation_delay, account)
        end
      end

      context 'when both migration and computation are done' do
        before do
          allow(FreddyConfigs).to receive(:agent_skills_config).and_return({
            is_migration_done: true,
            is_computation_done: true
          })
        end

        it 'does not send notification' do
          expect(SkillCore::Mailer::SkillRoutingMailer).not_to receive(:send_with_sidekiq)
          worker.send(:check_and_notify_computation_delay, account)
        end
      end
    end

    describe '#send_delay_notification_emails' do
      before do
        allow(SkillCore::Mailer::SkillRoutingMailer).to receive(:send_with_sidekiq)
      end

      it 'calls SkillRoutingMailer with correct parameters' do
        expect(SkillCore::Mailer::SkillRoutingMailer).to receive(:send_with_sidekiq).with(
          :computation_delay_notification,
          described_class::TEAM_EMAIL_ADDRESSES,
          account_id
        )
        worker.send(:send_delay_notification_emails, account_id)
      end
    end
  end
end
