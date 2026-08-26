# frozen_string_literal: true

module ServiceBot
  class CallbackProcessor
    NOTIFICATION_THRESHOLDS = [80].freeze  # Can add more thresholds here

    def initialize(params:)
      @params = params.with_indifferent_access
      @account = Account.current
    end

    def call
      update_session_balance
      send_va_billing_notification
    end

    private

    def update_session_balance
      current_or_new_configs.update(config: session_balance_configs.deep_merge(session_balance_params).with_indifferent_access)
    end

    def send_va_billing_notification
      exceeded_thresholds.each do |threshold|
        next if notification_already_sent_for?(threshold)  # Skip if already sent

        # Send notification
        ServiceBot::PushVaBillingNotification.new.call

        # Mark notification as sent for this threshold
        mark_notification_sent(threshold)
      end
    end

    def session_balance_configs
      current_or_new_configs.config || {}
    end

    def current_or_new_configs
      @account.configs.va_session || @account.configs.new(config_type: Config::TYPES[:va_session])
    end

    # Fetch remaining balance & threshold, and calculate usage percentage
    def session_balance_params
      balance_data = @params.dig(:payload, :balances)&.first || {}
      {
        remaining_balance: balance_data[:value] || 0,  # Remaining balance
        total_threshold: balance_data[:threshold] || 1  # Prevent division by zero
      }
    end

    # Check if usage percentage crosses an unsent threshold
    def exceeded_thresholds
      @exceeded_thresholds ||= begin
        used_percentage = ((session_balance_params[:total_threshold] - session_balance_params[:remaining_balance]).to_f / session_balance_params[:total_threshold]) * 100
        NOTIFICATION_THRESHOLDS.select { |threshold| used_percentage >= threshold }
      end
    end

    # Check if a notification for this threshold was already sent
    def notification_already_sent_for?(threshold)
      sent_thresholds = (current_or_new_configs.config[:sent_notification_thresholds] || [])
      sent_thresholds.include?(threshold)
    end

    # Mark notification as sent for this threshold
    def mark_notification_sent(threshold)
      sent_thresholds = (current_or_new_configs.config[:sent_notification_thresholds] || [])
      sent_thresholds << threshold

      current_or_new_configs.update(config: session_balance_configs.merge(sent_notification_thresholds: sent_thresholds.uniq))
    end
  end
end
