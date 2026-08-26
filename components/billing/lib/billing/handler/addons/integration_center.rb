# frozen_string_literal: true
module Billing::Handler::Addons
  class IntegrationCenter
    class << self
      def call(addon: , subscription:, options: {} )
        begin

         # options will have key called operation with values added -
         #  - added [addon added]
         #  - removal [addon removed]
         #  - updated [addon modified]
         #  - renewed [addon renewed]
         # eg {:operation=>:updated}

        Rails.logger.info("Connector App Tasks Billing Callback:: Addon options :: #{options.inspect} :: Addon :: #{addon.inspect}")
        return if options[:operation] == :renewed
        quantity = addon.try(:[], :quantity)
        workato_client.plan_update(addon_params(options, quantity))
        rescue => e
          Rails.logger.tagged("INTEGRATION-CENTER-ADDON-HANDLER-#{current_account.id}") { Rails.logger.error("Error calling Workato plan_update for #{current_account.id} Error: #{e}\nMessage: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}") }
        end
      end

      def callback_events
        [:SUBSCRIPTION_RENEWED]
      end

      def addon_name
        :connector_app_tasks
      end

      private

      def current_account
        Account.current
      end

      def addon_params(options, quantity)
        { 
          operation: options[:operation],
          quantity: quantity.to_i,
          renewal_period: current_account.subscription.renewal_period,
          start_date: current_account.subscription.billing_cycle_start_date.to_s,
          one_time: options[:non_recurring]
        }
      end

      def workato_client
        Workato::Client.new
      end
    end
  end
end
