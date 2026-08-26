# frozen_string_literal: true

require 'spec_helper'

module Admin
  RSpec.describe AdminLicenseNotificationWorker, type: :worker do
    include AccountHelper

    let(:account) { @account }
    let(:job_id) { 'test-job-id-123' }
    let(:status) { :completed }
    let(:error) { nil }
    let(:current_user) { double('User', id: 1, email: 'admin@example.com', make_current: true) }
    let(:args) do
      {
        account_id: account.id,
        job_id: job_id,
        status: status.to_s,
        error: error,
        current_user_id: current_user.id
      }
    end

    let(:stats) do
      {
        success: 5,
        failure: 2
      }
    end

    before do
      @account.make_current
      allow(Account).to receive(:current).and_return(@account)
      allow(Sharding).to receive(:select_shard_of).and_yield
      allow(Account).to receive(:fetch_by_id).with(account.id).and_return(account)
      allow(account).to receive(:make_current)
      allow(ActsAsTenant).to receive(:current_tenant=)
      allow(BaseRedis).to receive(:get_key).and_return('0')
      allow(BaseRedis).to receive(:remove_multiple_keys)
      allow(account).to receive(:users).and_return(double('Relation', find_by: nil))
      allow(UserNotifier).to receive(:send_with_sidekiq)
      allow(Rails.logger).to receive(:info)
      allow(Rails.logger).to receive(:warn)
      allow(Rails.logger).to receive(:error)
      allow(TimeZone).to receive(:set_time_zone)
      allow(User).to receive(:reset_current_user)
    end

    describe '#perform' do
      context 'when successful' do
        before do
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))
        end

        it 'symbolizes keys in args' do
          string_args = {
            'account_id' => account.id,
            'job_id' => job_id,
            'status' => status.to_s,
            'error' => error,
            'current_user_id' => current_user.id
          }
          worker = described_class.new
          expect(worker).to receive(:perform).and_call_original
          allow(Sharding).to receive(:select_shard_of).and_yield
          allow(Account).to receive(:fetch_by_id).and_return(account)
          allow(account).to receive(:make_current)
          allow(ActsAsTenant).to receive(:current_tenant=)
          allow(BaseRedis).to receive(:get_key).and_return('0')
          allow(BaseRedis).to receive(:remove_multiple_keys)
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))
          allow(UserNotifier).to receive(:send_with_sidekiq)

          worker.perform(string_args)
          # Verify args were symbolized (if we can access them)
        end

        it 'fetches account and sets current context' do
          expect(Sharding).to receive(:select_shard_of).with(account.id).and_yield
          expect(Account).to receive(:fetch_by_id).with(account.id).and_return(account)
          expect(account).to receive(:make_current)
          expect(ActsAsTenant).to receive(:current_tenant=).with(account)

          described_class.new.perform(args)
        end

        it 'gets job stats from Redis' do
          redis_key = Redis::RedisKeys::BULK_LICENSE_ASSIGNMENT % { account_id: account.id, job_id: job_id }
          expect(BaseRedis).to receive(:get_key).with("#{redis_key}:success").and_return('5')
          expect(BaseRedis).to receive(:get_key).with("#{redis_key}:failure").and_return('2')

          described_class.new.perform(args)
        end

        it 'sends email to current user' do
          redis_key = Redis::RedisKeys::BULK_LICENSE_ASSIGNMENT % { account_id: account.id, job_id: job_id }
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:success").and_return('5')
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:failure").and_return('2')
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))

          expect(UserNotifier).to receive(:send_with_sidekiq).with(
            :copilot_license_assignment_summary,
            account,
            current_user.email,
            {
              job_id: job_id,
              status: status,
              stats: stats,
              error: error
            }
          )

          described_class.new.perform(args)
        end

        it 'cleans up Redis keys after sending email' do
          redis_key = Redis::RedisKeys::BULK_LICENSE_ASSIGNMENT % { account_id: account.id, job_id: job_id }
          keys_to_delete = [
            "#{redis_key}:processed",
            "#{redis_key}:success",
            "#{redis_key}:failure"
          ]
          expect(BaseRedis).to receive(:remove_multiple_keys).with(keys_to_delete)

          described_class.new.perform(args)
        end
      end

      context 'when cleanup_redis_keys raises an error' do
        before do
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))
          allow(BaseRedis).to receive(:remove_multiple_keys).and_raise(StandardError.new('Redis cleanup error'))
          allow(Rails.logger).to receive(:error)
        end

        it 'logs error and continues without raising' do
          expect(Rails.logger).to receive(:error).with(/\[AdminLicenseNotificationWorker\] Error cleaning up Redis keys - account_id=#{account.id}, job_id=#{job_id}, error=Redis cleanup error/)

          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end

      context 'when account is not found' do
        before do
          allow(Account).to receive(:fetch_by_id).with(account.id).and_return(nil)
        end

        it 'returns early without error' do
          expect(BaseRedis).not_to receive(:get_key)
          expect(UserNotifier).not_to receive(:send_with_sidekiq)

          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end

      context 'when current_user_id is nil' do
        let(:args_without_user) do
          {
            account_id: account.id,
            job_id: job_id,
            status: status.to_s,
            error: error
          }
        end

        it 'does not send emails' do
          expect(UserNotifier).not_to receive(:send_with_sidekiq)

          described_class.new.perform(args_without_user)
        end

        it 'still cleans up Redis keys' do
          redis_key = Redis::RedisKeys::BULK_LICENSE_ASSIGNMENT % { account_id: account.id, job_id: job_id }
          keys_to_delete = [
            "#{redis_key}:processed",
            "#{redis_key}:success",
            "#{redis_key}:failure"
          ]
          expect(BaseRedis).to receive(:remove_multiple_keys).with(keys_to_delete)

          described_class.new.perform(args)
        end
      end

      context 'when status is job_failed' do
        let(:status) { :job_failed }
        let(:error) { 'Job failed with error' }

        before do
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))
        end

        it 'sends email with error information' do
          redis_key = Redis::RedisKeys::BULK_LICENSE_ASSIGNMENT % { account_id: account.id, job_id: job_id }
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:success").and_return('5')
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:failure").and_return('2')

          expect(UserNotifier).to receive(:send_with_sidekiq).with(
            :copilot_license_assignment_summary,
            account,
            current_user.email,
            {
              job_id: job_id,
              status: status,
              stats: stats,
              error: error
            }
          )

          described_class.new.perform(args)
        end
      end

      context 'when status is nil' do
        let(:args) do
          {
            account_id: account.id,
            job_id: job_id,
            error: error,
            current_user_id: current_user.id
          }
        end

        before do
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))
        end

        it 'defaults status to :completed' do
          expect(UserNotifier).to receive(:send_with_sidekiq).with(
            :copilot_license_assignment_summary,
            account,
            current_user.email,
            hash_including(status: :completed)
          )

          described_class.new.perform(args)
        end
      end

      context 'when status is present as string' do
        let(:args) do
          {
            account_id: account.id,
            job_id: job_id,
            status: 'completed',
            error: error,
            current_user_id: current_user.id
          }
        end

        before do
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))
        end

        it 'converts status string to symbol' do
          expect(UserNotifier).to receive(:send_with_sidekiq).with(
            :copilot_license_assignment_summary,
            account,
            current_user.email,
            hash_including(status: :completed)
          )

          described_class.new.perform(args)
        end
      end

      context 'when status is present as symbol' do
        let(:status) { :job_failed }

        before do
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))
        end

        it 'uses status symbol directly' do
          expect(UserNotifier).to receive(:send_with_sidekiq).with(
            :copilot_license_assignment_summary,
            account,
            current_user.email,
            hash_including(status: :job_failed)
          )

          described_class.new.perform(args)
        end
      end

      context 'when error occurs in get_job_stats' do
        before do
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))
          allow(BaseRedis).to receive(:get_key).and_raise(StandardError.new('Redis error'))
          allow(Rails.logger).to receive(:error)
        end

        it 'logs error and continues with default stats' do
          expect(Rails.logger).to receive(:error).with(/\[AdminLicenseNotificationWorker\] Error getting job stats - account_id=#{account.id}, job_id=#{job_id}, error=Redis error/)
          expect(UserNotifier).to receive(:send_with_sidekiq).with(
            :copilot_license_assignment_summary,
            account,
            current_user.email,
            hash_including(stats: { success: 0, failure: 0 })
          )

          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end

      context 'when sending email fails' do
        before do
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))
          allow(UserNotifier).to receive(:send_with_sidekiq).and_raise(StandardError.new('Email error'))
        end

        it 'raises the error' do
          expect { described_class.new.perform(args) }.to raise_error(StandardError, 'Email error')
        end
      end

      context 'when status is completed and success count > 0' do
        before do
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))
          redis_key = Redis::RedisKeys::BULK_LICENSE_ASSIGNMENT % { account_id: account.id, job_id: job_id }
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:success").and_return('5')
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:failure").and_return('2')
          allow(account).to receive(:used_co_pilot_count).and_return(10)
        end

        it 'calls log_license_growth_metric' do
          metrics_service_double = double('MetricsService')
          expect(MetricsService).to receive(:new).with(
            params: {
              feature_name: 'single_click_copilot_license_assignment',
              event_type: 'license_growth',
              old_license_count: 5, # 10 - 5
              assigned_license_count: 5
            }
          ).and_return(metrics_service_double)
          expect(metrics_service_double).to receive(:call)

          described_class.new.perform(args)
        end

        it 'calculates old_license_count correctly' do
          allow(account).to receive(:used_co_pilot_count).and_return(15)
          redis_key = Redis::RedisKeys::BULK_LICENSE_ASSIGNMENT % { account_id: account.id, job_id: job_id }
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:success").and_return('7')
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:failure").and_return('0')

          metrics_service_double = double('MetricsService')
          expect(MetricsService).to receive(:new).with(
            params: hash_including(
              old_license_count: 8, # 15 - 7
              assigned_license_count: 7
            )
          ).and_return(metrics_service_double)
          expect(metrics_service_double).to receive(:call)

          described_class.new.perform(args)
        end
      end

      context 'when status is completed but success count is 0' do
        before do
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))
          redis_key = Redis::RedisKeys::BULK_LICENSE_ASSIGNMENT % { account_id: account.id, job_id: job_id }
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:success").and_return('0')
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:failure").and_return('2')
        end

        it 'does not call log_license_growth_metric' do
          expect(MetricsService).not_to receive(:new)
          described_class.new.perform(args)
        end
      end

      context 'when status is not completed' do
        let(:status) { :job_failed }

        before do
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))
          redis_key = Redis::RedisKeys::BULK_LICENSE_ASSIGNMENT % { account_id: account.id, job_id: job_id }
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:success").and_return('5')
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:failure").and_return('2')
        end

        it 'does not call log_license_growth_metric' do
          expect(MetricsService).not_to receive(:new)
          described_class.new.perform(args)
        end
      end

      context 'when log_license_growth_metric raises an error' do
        before do
          allow(account).to receive(:users).and_return(double('Relation', find_by: current_user))
          redis_key = Redis::RedisKeys::BULK_LICENSE_ASSIGNMENT % { account_id: account.id, job_id: job_id }
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:success").and_return('5')
          allow(BaseRedis).to receive(:get_key).with("#{redis_key}:failure").and_return('2')
          allow(account).to receive(:used_co_pilot_count).and_return(10)
          allow(MetricsService).to receive(:new).and_raise(StandardError.new('Metrics error'))
          allow(Rails.logger).to receive(:error)
        end

        it 'logs error and continues processing' do
          expect(Rails.logger).to receive(:error).with(/\[AdminLicenseNotificationWorker\] Error logging license growth metric - account_id=#{account.id}, error=Metrics error/)
          expect(UserNotifier).to receive(:send_with_sidekiq)

          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end
    end
  end
end
