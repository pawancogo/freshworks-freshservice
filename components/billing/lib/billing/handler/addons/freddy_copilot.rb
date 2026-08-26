# frozen_string_literal: true

module Billing
  module Handler
    module Addons
      class FreddyCopilot
        class << self
          def call(addon: , subscription:, options: {} )
            current_account.enable_freddy_banner if (options[:operation] == :addition) && active?
          end

          def active?
            current_account.subscription_from_cache.active?
          end

          def current_account
            Account.current
          end
        end
      end
    end
  end
end
