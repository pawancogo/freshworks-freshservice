# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
module Subscription::CloudTypes
  class << self
    def esm?
      cached_cloud_type == :esm
    end

    def cached_cloud_type
      RequestStore.store[:cached_account_cloud_type] ||= current_account_cloud_type
    end

    def set_current_as(cloud_type)
      validate_cloud_type(cloud_type)
      RequestStore.store[:cached_account_cloud_type] = cloud_type
    end

    def clear_cached_cloud_type
      RequestStore.delete(:cached_account_cloud_type)
    end

    private

    def validate_cloud_type(cloud_type)
      raise "Invalid cloud type: #{cloud_type}" unless Subscription::CLOUD_TYPES.key?(cloud_type)
    end

    def current_account_cloud_type
      return unless Account.current

      subscription_cloud_type || mode_based_default_cloud_types
    end

    def subscription_cloud_type
      Account.current.subscription_from_cache.cloud_type&.dig('name')&.downcase&.to_sym
    end

    def mode_based_default_cloud_types
      WorkspaceStrategies::Helpers::AccountSubscription.fetch('default_cloud_type')
    end
  end

  module AccountHelper
    def esm_cloud_type?
      ::Subscription::CloudTypes.esm?
    end

    def cloud_type
      ::Subscription::CloudTypes.cached_cloud_type
    end
  end
end
