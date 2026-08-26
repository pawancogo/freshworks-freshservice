# frozen_string_literal: true

# always include this as the final filter/module in any controller
module DataVersion
  module ControllerCaching
    extend ActiveSupport::Concern

    module ClassMethods
      def cached_response(action_entity_map:)
        raise ArgumentError, 'Invalid action_entity_map' unless action_entity_map.is_a?(Hash) && action_entity_map.present?

        cattr_reader :cached_entity_map
        around_action :respond_from_cache, if: -> do
          private_api? && cached_entity_map.key?(action_name.to_sym)
        end

        class_variable_set(:@@cached_entity_map, action_entity_map.symbolize_keys!)
      end
    end

    private

    def respond_from_cache
      if cached_response_data.present?
        response.body = cached_response_data

        response.headers['Content-Type'] = 'application/json; charset=utf-8'
      else
        yield
        MemcacheKeys.cache(cached_response_key, response.body, 30.days.to_i)
      end
    end

    def cached_response_key
      @_cached_response_key ||= begin
        version_key = DataVersion::Account.version_for(account_id: current_account.id, entity: cached_response_entity)
        cache_token = DataVersion::Account.api_cache_key(entity: cached_response_entity)

        MemcacheKeys.multi_key(cache_token, current_account.id, "#{request.path}/#{I18n.locale}/#{version_key}")
      end
    end

    def cached_response_data
      @_cached_response_data ||= MemcacheKeys.get_from_cache(cached_response_key)
    end

    def cached_response_entity
      cached_entity_map[action_name.to_sym]
    end
  end
end
