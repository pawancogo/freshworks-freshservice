# frozen_string_literal: true

module Cache
  module Memcache
    module Entity
      def entity_logo_url_from_cache
        get_entity_logo_url(:entity_logo, :original, :@entity_logo_url_from_cache)
      end
      alias_method :logo_url, :entity_logo_url_from_cache

      def entity_logo_url_low_res_from_cache
        return entity_logo_url_from_cache if entity_logo.blank?
        low_res_path = entity_logo.content.path(:logo)
        return entity_logo_url_from_cache unless CloudAdapter::Storage.exists?(low_res_path, entity_logo.content.bucket_name)
        get_entity_logo_url(:entity_logo_low_res, :logo, :@entity_logo_url_low_res_from_cache)
      end
      alias_method :logo_url_low_res, :entity_logo_url_low_res_from_cache

      def clear_entity_logo_url_cache
        remove_instance_variable(:@entity_logo_url_from_cache) if defined?(@entity_logo_url_from_cache)
        remove_instance_variable(:@entity_logo_url_low_res_from_cache) if defined?(@entity_logo_url_low_res_from_cache)
        key = MemcacheKeys.multi_key(:entity_logo, display_id, account_id)
        MemcacheKeys.delete_from_cache(key)
        key = MemcacheKeys.multi_key(:entity_logo_low_res, display_id, account_id)
        MemcacheKeys.delete_from_cache(key)
      end

      def helpdesk_permissible_domains_from_cache
        @helpdesk_permissible_domains_from_cache ||=
          begin
            key = entity_cached_key(:entity_helpdesk_permissible_domains)
            MemcacheKeys.fetch(key) { helpdesk_permissible_domains.pluck(:domain) }
          end
      end

      def clear_helpdesk_permissible_domains_from_cache
        @helpdesk_permissible_domains_from_cache = nil
        key = entity_cached_key(:entity_helpdesk_permissible_domains)
        MemcacheKeys.delete_from_cache(key)
      end

      private

      def entity_cached_key(key)
        MemcacheKeys.multi_key(key, account_id, display_id)
      end

      def get_entity_logo_url(logo_type, content_type, cache_key)
        return instance_variable_get(cache_key) if instance_variable_defined?(cache_key)
        logo_url_val = begin
          key = MemcacheKeys.multi_key(logo_type, display_id, account_id)
          MemcacheKeys.fetch(key, ::Entity::Constants::ENTITY_LOGO_EXPIRY) do
            if entity_logo.blank?
              { entity_logo_meta: { logo_icon: logo_icon, logo_id: logo_id } }
            else
              { entity_logo_meta: { content_path: entity_logo.content.path(content_type), bucket_name: entity_logo.content.bucket_name, logo_icon: logo_icon, logo_id: logo_id } }
            end
          end
        end
        logo_url_val = logo_url_val.present? ? CloudAdapter::Storage.url_for(logo_url_val.dig(:entity_logo_meta, :content_path), logo_url_val.dig(:entity_logo_meta, :bucket_name), expires_in: ::Entity::Constants::ENTITY_LOGO_EXPIRY, secure: true) : nil
        instance_variable_set(cache_key, logo_url_val)
        logo_url_val
      end
    end
  end
end
