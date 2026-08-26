# frozen_string_literal: true

module Freddy
  class CopilotLicenseUsageReportEmailWorker < BaseWorker
    sidekiq_options queue: :freddy_copilot_metrics, retry: 3

    LOG_TAG = 'Freddy::CopilotLicenseUsageReportEmailWorker'

    def perform(args = {})
      args.deep_symbolize_keys!
      account_id = args[:current_account_id]

      return unless account_id

      Sharding.select_shard_of(account_id) do
        process_email_delivery(account_id)
      end
    end

    private

    def process_email_delivery(account_id)
      if already_sent_this_month?(account_id)
        Rails.logger.info log_message('Skipping: already sent this month', account_id: account_id)
        return
      end

      mark_as_sent(account_id)
      account = Account.fetch_by_id(account_id).make_current
      Rails.logger.info log_message('processed', account_id: account_id)

      unless account.show_freddy_copilot_notifications?
        Rails.logger.info log_message('Skipping: show_freddy_copilot_notifications? is false', account_id: account_id)
        return
      end

      admin_emails = fetch_admin_emails
      return if admin_emails.empty?

      send_emails(account, admin_emails)
      Rails.logger.info log_message('Email sent successfully', account_id: account_id, recipients_count: admin_emails.count)
    rescue StandardError => e
      Rails.logger.error log_message('Failed to send email', account_id: account_id, error: e.message)
      Rails.logger.error e.backtrace.join("\n")
      NewRelic::Agent.notice_error(e, custom_params: { account_id: account_id })
      remove_sent_key(account_id)
      raise
    ensure
      Account.reset_current_account
    end

    def fetch_admin_emails
      admin_users = Account.current.account_managers
                           .where(active: true, blocked: false)
      return [] if admin_users.empty?
      log_admin_email_metric(admin_users.ids)
      admin_users.pluck(:email).compact.uniq
    end

    def send_emails(account, admin_emails)
      EmailHelper.batch_emails(admin_emails) do |batch_recipients|
        Freddy::CopilotLicenseUsageReportMailer.send_report(
          account: account,
          to_emails: batch_recipients
        ).deliver_custom
      end
    end

    def log_message(message, **params)
      param_string = params.map { |k, v| "#{k}=#{v}" }.join(', ')
      "[#{LOG_TAG}] #{message}#{param_string.present? ? " | #{param_string}" : ''}"
    end

    def already_sent_this_month?(account_id)
      key = email_sent_key(account_id)
      BaseRedis.get_key(key).present?
    end

    def mark_as_sent(account_id)
      key = email_sent_key(account_id)
      BaseRedis.set_key_and_expiry(key, '1', Freddy::CopilotConstants::EMAIL_SENT_TTL)
    end

    def remove_sent_key(account_id)
      key = email_sent_key(account_id)
      BaseRedis.remove_key(key)
    end

    def email_sent_key(account_id)
      month = Time.current.strftime('%Y-%m')
      Redis::RedisKeys::COPILOT_LICENSE_USAGE_EMAIL_SENT % { account_id: account_id, month: month }
    end

    def log_admin_email_metric(admin_ids)
      account = Account.current
      stats_key = Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: account.id }
      stats = BaseRedis.get_full_hash(stats_key) || {}
      metrics = { total_assisted_tickets: stats.fetch('total_assisted_tickets', 0).to_i }

      MetricsService.new(
        params: {
          feature_name: 'single_click_copilot_license_assignment',
          event_type: 'admin_email_sent',
          admin_ids: admin_ids,
          low_metrics: Freddy::CopilotMetricHelper.low_metrics?(account: account, metrics: metrics)
        }
      ).call
    rescue => e
      Rails.logger.error log_message('Error logging admin email metric', account_id: Account.current&.id, error: e.message)
    end
  end
end
