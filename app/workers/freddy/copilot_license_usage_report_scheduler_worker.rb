# frozen_string_literal: true

module Freddy
  class CopilotLicenseUsageReportSchedulerWorker < BaseWorker
    sidekiq_options queue: :freddy_copilot_metrics, retry: 3

    def perform(_args = {})
      current_month = Time.current.strftime('%Y-%m')

      Rails.logger.info log_message("Starting scheduler for month=#{current_month}")

      process_accounts

      Rails.logger.info log_message("Completed scheduler for month=#{current_month}")
    end

    private

    def process_accounts
      subscription_plan_ids = [
        SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro],
        SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      ]

      Sharding.execute_on_all_shards do
        eligible_accounts(subscription_plan_ids).find_each(batch_size: 100) do |account|
          account.make_current
          ActsAsTenant.current_tenant = account
          process_account(account)
        ensure
          Account.reset_current_account
          ActsAsTenant.current_tenant = nil
        end
      end
    end

    def eligible_accounts(plan_ids)
      Account.joins(:subscription)
             .where("subscriptions.state IN ('trial', 'active')")
             .where('subscriptions.subscription_plan_id IN (?)', plan_ids)
    end

    def process_account(account)
      enqueue_email_delivery(account) if eligible_for_report?(account) && metrics_present?(account)
    end

    def eligible_for_report?(account)
      account.freddy_copilot_addon? && account.subscription_from_cache.active?
    end

    def metrics_present?(account)
      stats_key = Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: account.id }
      existing_stats = BaseRedis.get_full_hash(stats_key)
      Rails.logger.info log_message("Metrics check for account_id=#{account.id}, stats=#{existing_stats.inspect}")

      existing_stats.present?
    end

    def enqueue_email_delivery(account)
      Rails.logger.info log_message("Enqueuing email delivery for account_id=#{account.id}")

      SidekiqWorker.enqueue(
        Freddy::CopilotLicenseUsageReportEmailWorker,
        {
          current_account_id: account.id
        }
      )
    end

    def log_message(message)
      "[Freddy::CopilotLicenseUsageReport] #{message}"
    end
  end
end
