# frozen_string_literal: true

module Billing
  module Handler
    module Addons
      class Fsitim
        class << self
          def call(addon: , subscription:, options: {} )
            Rails.logger.info("Fsitim Billing Callback:: Addon options :: #{options.inspect} :: Addon :: #{addon.inspect}")
            #D42 service, listens to subscription change event for updating addon lifecycle changes in their service,
            # So we are pushing the subscription event explicitly for d42 addon changes
            subscription.addons_changed = true
            subscription.safe_send(:push_to_central_v2)
          end
        end
      end
    end
  end
end
