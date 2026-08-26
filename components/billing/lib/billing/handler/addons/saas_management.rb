# frozen_string_literal: true
module Billing::Handler::Addons
  class SaasManagement
    class << self
      def call(addon: , subscription: , options: {})
        subscription.saas_user_limit = addon[:quantity]
        subscription.sneaky_save_and_clear_cache
      end
    end
  end
end
