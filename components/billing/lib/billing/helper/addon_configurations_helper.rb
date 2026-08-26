# frozen_string_literal: true
module Billing
  module Helper
    module AddonConfigurationsHelper
      include AddonConfigConstants

      def try_auto_recharge(non_recurring_type)
        return unless current_account.subscription.active?
        buy_now(recharge_quantity, non_recurring_type)
      end

      def on_recharge_failure(quantity, available_tasks, error_message)
        options = { quantity: quantity, last_updated_at: DateTime.now, status: 'failed' }
        update_addon_config(options)
        send_auto_rech_failure_mail(quantity, error_message, available_tasks)
      end

      def on_recharge_success(quantity)
        options = { quantity: quantity, last_updated_at: DateTime.now, status: 'success' }
        update_addon_config(options)
        send_auto_rech_success_mail(quantity)
      end

      private

      def buy_now(quantity, type)
        begin
          currency = current_account.currency_name.downcase
          charge_addon_res = Billing::Service::AddonService.invoices_charge_addon(quantity, "#{::Ubx::Constants::NON_RECURRING_ADDONS[:connector_apps]}_#{currency}")
          JSON.parse(charge_addon_res.body)
        rescue RestClient::Exception => e
          Rails.logger.info "Caught exception of class: #{e.class}"
          handle_http_errors(quantity, e)
        rescue StandardError => e
          raise e
        end
      end

      def send_auto_rech_failure_mail(recharge_quantity, error_msg, available_tasks)
        options = { recharge_packs: recharge_quantity, error_msg: error_msg, tasks_remaining: available_tasks }
        UserNotifier.send_with_sidekiq(:notify_auto_recharge, options, false)
      end

      def send_auto_rech_success_mail(recharge_quantity)
        options = { recharge_quantity: recharge_quantity }
        UserNotifier.send_with_sidekiq(:notify_auto_recharge, options, true)
      end

      def current_account
        Account.current
      end

      def workato_client
        Workato::Client.new
      end

      def update_addon_config(attributes)
        self.config ||= []
        self.config.push(attributes)
        save
      end

      def handle_http_errors(quantity, err)
        response_body = JSON.parse(err.response.body) rescue {}
        message = response_body["message"]
        task_usage = workato_client.task_usage
        tasks_remaining = task_usage[:task_limit] - task_usage[:task_count]
        on_recharge_failure(quantity, tasks_remaining, message) if response_body['error'].include?(UPDATE_FAILED_MSG) && err.response.code.eql?(400)
      end
    end
  end
end
