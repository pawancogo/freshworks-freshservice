# frozen_string_literal: true
module Cache
  module Memcache
    module Global
      class << self
        include Marketplace::ApiActions
        def subscription_plans_from_cache
          @subscription_plans_from_cache ||= MemcacheKeys.fetch(MemcacheKeys::ALL_SUBSCRIPTION_PLANS) do
            SubscriptionPlan.all.to_a
          end
        end

        def clear_subscription_plans_from_cache
          key = MemcacheKeys::ALL_SUBSCRIPTION_PLANS
          MemcacheKeys.delete_from_cache(key)
          @subscription_plans_from_cache = nil
        end

        def fetch_mkp_devops_apps_from_cache
          @devops_app ||= begin
            MemcacheKeys.fetch(MemcacheKeys::MARKETPLACE_DEVOPS_CATEGORY,  MarketplaceConfig::CACHE_INVALIDATION_TIME) do
              response = get_devops_apps
              response ? response : (return {}) # To prevent caching of error data, the function will return an empty hash if an error occurs
            end
          end
        end

        def clear_mkp_devops_apps_cache
          key = MemcacheKeys::MARKETPLACE_DEVOPS_CATEGORY
          MemcacheKeys.delete_from_cache(key)
          @devops_app = nil
        end
      end
    end
  end
end
