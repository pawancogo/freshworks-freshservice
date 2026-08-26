# frozen_string_literal: true
module Billing::Handler::Addons
  class ApiPackV3
    class << self
      include Helpdesk::ApiMethods
      def call(addon: , subscription:, options: {} )
        begin
          # Update the new API limit in Redis
          # When the addon is added, based on the quantity, the new limit is set in Redis
          # When the addon is removed, if the quantity is 1, the limit is set to the Pack 1 limit, otherwise it is removed from Redis
          quantity = addon&.dig(:quantity)
          case options[:operation]
            when :addition, :updated
              set_addon_api_limit(options[:operation], quantity)
            else
              set_addon_api_limit(options[:operation], nil)
          end

          # Register the updated limit in Fluffy
          SidekiqWorker.enqueue(UpdateFluffy, { account_id: Account.current.id, action: "update_account", granularity: "MINUTE" })

          # Send the email to fsdevops to notify the addon update
          reason = (options[:operation] == :addition) ? "Added API Pack" : "Removed API Pack"
          SubscriptionNotifier.api_pack_addon_update(Account.current, reason, quantity).deliver_custom
        rescue => e
          Rails.logger.info "Error while sending addon update email to devops. Error is #{e.inspect}"
        end
      end
    end
  end
end
