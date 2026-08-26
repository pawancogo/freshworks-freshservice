# frozen_string_literal: true

module Cache
  module Memcache
    # Entity form cache methods.
    # This module is included in the Account model via Cache::Memcache::Itil::Account.
    module EntityFormCache
      include MemcacheKeys

      # Fetches the entity form from the cache.
      # If the form is not found in the cache, it retrieves the form and includes its fields.
      # Any errors encountered during the fetch are reported to NewRelic.
      #
      # @return [Object, nil] the entity form with included fields for the current account.
      def entity_form_from_cache
        return @entity_form_from_cache if instance_variable_defined?(:@entity_form_from_cache)
        return nil if @entity_form_cache_loading

        @entity_form_cache_loading = true
        key = ENTITY_FORM % { account_id: id }
        begin
          Rails.logger.info "EntityForm:: Populating cache account: #{id}"
          @entity_form_from_cache = MemcacheKeys.fetch(key) { entity_form.include_fields }
        rescue => e
          NewRelic::Agent.notice_error(e.inspect)
        ensure
          @entity_form_cache_loading = false
        end
        @entity_form_from_cache
      end

      # Clears the entity form from the cache.
      def clear_entity_form_from_cache
        key = ENTITY_FORM % { account_id: id }
        MemcacheKeys.delete_from_cache key
        Rails.logger.info "EntityForm:: cache cleared for account: #{id}"
        remove_instance_variable(:@entity_form_from_cache) if instance_variable_defined?(:@entity_form_from_cache)
      end
    end
  end
end
