# frozen_string_literal: true
module WorkspaceStrategies
  module Helpers
    module AccountSubscription
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[daypass_addon_id default_cloud_type].freeze
      end

      def msp_daypass_addon_id(day_pass_discounted:, subscription_plan:, product_name:)
        "msp_#{subscription_plan}_daypass_#{Subscription::Currencies::Constants::ID_CURRENCY_MAPPING[Account.current.subscription_from_cache.subscription_currency_id].downcase}"
      end
      def itsm_daypass_addon_id(day_pass_discounted:, subscription_plan:, product_name:)
        return BaseRedis.get_key(Itil::RedisKeys::DAY_PASS_DISCOUNTED_ACCS % {account_id: Account.current.id}) if day_pass_discounted
        return "#{product_name}_#{subscription_plan}_daypass_#{Subscription::Currencies::Constants::ID_CURRENCY_MAPPING[Account.current.subscription_from_cache.subscription_currency_id].downcase}" if product_name.present?
        subscription_plan
      end

      def itsm_default_cloud_type
        :itsm
      end

      def msp_default_cloud_type
        :msp
      end
    end
  end
end
