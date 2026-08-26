# frozen_string_literal: true
class ProcessApiV1DeprecationAdminNotification < BaseWorker
  sidekiq_options queue: :api_v1_deprecation

  def perform(args)
    Sharding.run_on_all_replicas do
      AccountIterator.each(joins: :subscription ) do |account|
        next if !account.api_v1_deprecation_notification? || account.api_v1_restricted?
        if suspended_months_ago(account)
          Rails.logger.info "API_V1_DEPRECATION_NOTIFICATION: Account id: #{account.id}, Notification flag Enabled: #{account.api_v1_deprecation_notification?}, Type C account: #{!account.api_v1_restricted?}"
          next
        end
        SidekiqWorker.enqueue(ApiV1DeprecationAdminNotificationWorker, account_id: account.id)
      end
    end
  end

  def suspended_months_ago(account)
    account.subscription.suspended? && account.subscription.updated_at < 6.months.ago
  end
end
