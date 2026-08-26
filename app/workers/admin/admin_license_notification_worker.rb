# frozen_string_literal: true

module Admin
  class AdminLicenseNotificationWorker < BaseWorker
    sidekiq_options queue: :admin_license_notification, retry: 3

    def perform(args)
      args.symbolize_keys!
      account_id = args[:account_id]
      job_id = args[:job_id]
      status = args[:status]&.to_sym || :completed
      error = args[:error]
      @current_user_id = args[:current_user_id]

      Sharding.select_shard_of(account_id) do
        account = Account.fetch_by_id(account_id)
        return unless account

        account.make_current
        ActsAsTenant.current_tenant = account
        set_current_user(args)

        stats = get_job_stats(account_id, job_id)
        log_license_growth_metric(stats[:success]) if status == :completed && stats[:success] > 0
        send_admin_email(account, job_id, status, stats, error)
        cleanup_redis_keys(account_id, job_id)
      end
    end

    private

    def get_job_stats(account_id, job_id)
      redis_key = Redis::RedisKeys::BULK_LICENSE_ASSIGNMENT % { account_id: account_id, job_id: job_id }

      {
        success: BaseRedis.get_key("#{redis_key}:success").to_i,
        failure: BaseRedis.get_key("#{redis_key}:failure").to_i
      }
    rescue => e
      Rails.logger.error "[AdminLicenseNotificationWorker] Error getting job stats - account_id=#{account_id}, job_id=#{job_id}, error=#{e.message}"
      { success: 0, failure: 0 }
    end

    def cleanup_redis_keys(account_id, job_id)
      redis_key = Redis::RedisKeys::BULK_LICENSE_ASSIGNMENT % { account_id: account_id, job_id: job_id }
      keys_to_delete = [
        "#{redis_key}:processed",
        "#{redis_key}:success",
        "#{redis_key}:failure"
      ]

      BaseRedis.remove_multiple_keys(keys_to_delete)
    rescue => e
      Rails.logger.error "[AdminLicenseNotificationWorker] Error cleaning up Redis keys - account_id=#{account_id}, job_id=#{job_id}, error=#{e.message}"
    end

    def send_admin_email(account, job_id, status, stats, error)
      return unless @current_user_id

      user = account.users.find_by(id: @current_user_id)
      return unless user&.email

      UserNotifier.send_with_sidekiq(
        :copilot_license_assignment_summary,
        account,
        user.email,
        {
          job_id: job_id,
          status: status,
          stats: stats,
          error: error
        }
      )
    end

    def log_license_growth_metric(assigned_count)
      current_count = Account.current.used_co_pilot_count
      old_count = current_count - assigned_count

      MetricsService.new(
        params: {
          feature_name: 'single_click_copilot_license_assignment',
          event_type: 'license_growth',
          old_license_count: old_count,
          assigned_license_count: assigned_count
        }
      ).call
    rescue => e
      Rails.logger.error "[AdminLicenseNotificationWorker] Error logging license growth metric - account_id=#{Account.current.id}, error=#{e.message}"
    end
  end
end
