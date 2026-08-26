# frozen_string_literal: true

module Freshservice
  module Kbase
    # This module provides methods to fetch kbase links from the freshservice_kbase.yml file.
    # It uses Memcached to cache individual links over YAML.
    #
    # Example usage:
    #   Freshservice::Kbase.fetch_meta(key: 'some_key')
    #   Freshservice::Kbase.fetch_meta(key: 'some_key', modifiers: ['plan'])
    #   Freshservice::Kbase.fetch_link(key: 'some_key')
    #   Freshservice::Kbase.fetch_link(key: 'some_key', modifiers: ['pod', 'plan'])
    #   Freshservice::Kbase.clear_cache
    extend  self

    # Fetch a specific kbase object by key
    # @return [Hash] The kbase object
    # @param key [String] The key to fetch the kbase object
    # @param modifiers [Array] An array of modifiers to apply to the kbase object
    # @example
    #   Freshservice::Kbase.fetch_meta(key: 'email_configs')
    #   # => {
    #         "url" => "https://support.freshservice.com/a/solutions/articles/email-mailboxes",
    #         "custom_mailbox": {
    #           "gmail": {
    #             "url": "https://support.freshservice.com/a/solutions/articles/custom-mailbox-gmail"
    #             "msp_url": "https://msp.support.freshservice.com/a/solutions/articles/custom-mailbox-gmail"
    #           }
    #         }
    #       }
    # @raise [RuntimeError] If the kbase entry is not found for the given key
    def fetch_meta(key:, modifiers: [])
      fetch_one(key: key, modifiers: modifiers)
    end

    # Fetch kbase link by key
    # @return [String] The URL of the kbase link
    # @param key [String] The key to fetch the kbase link
    # @param modifiers [Array] An array of modifiers to apply to the kbase link
    # @example
    #   Freshservice::Kbase.fetch_link(key: 'email_configs', modifiers: ['custom_mailbox', 'gmail'])
    #   # => "https://support.freshservice.com/a/solutions/articles/custom-mailbox-gmail"
    # @example
    #   Account.current.mode
    #   # => "msp"
    #   fetch_link(key: 'email_configs', modifiers: ['custom_mailbox', 'gmail'])
    #   # => "https://msp.support.freshservice.com/a/solutions/articles/custom-mailbox-gmail"
    # @raise [RuntimeError] If the kbase entry is not found for the given key
    # NOTE:
    # account_type specific url will be given preference if #{account_type}_url is defined

    def fetch_link(key:, modifiers: [])
      obj = fetch_meta(key: key, modifiers: modifiers)
      type = Account.current&.mode
      url_key = type ? "#{type}_url" : "url"
      obj.fetch(url_key, obj['url'])
    end

    # increase the redis key version, thereby clearing all cached keys
    # @return [Integer] The new cache version
    # @example
    #   Freshservice::Kbase.clear_cache
    #   # => Increments the cache version key in Redis and clears all cached keys
    def clear_cache
      BaseRedis.incr_key(cache_key)
    end

    private

    # Load kbase links from the YAML file
    # @return [Hash] The kbase links loaded from the YAML file
    # @example
    #   load_kbase_from_yaml
    #   # => {
    #         "email_configs" => {
    #           "url" => "https://support.freshservice.com/a/solutions/articles/email-mailboxes",
    #           "custom_mailbox" => {
    #             "gmail" => {
    #               "url" => "https://support.freshservice.com/a/solutions/articles/custom-mailbox-gmail"
    #             }
    #           }
    #         ....
    #         }
    #       }
    def load_kbase_from_yaml
      YAML.safe_load(File.read(Rails.root.join('config/freshservice/kbase.yml')))['support_articles']
    end

    # Fetch the global cache version from Redis for all kbase links
    # @return [String] The cache version
    # @example
    #   cache_version
    #   # => "1"
    #
    # This method is used to generate a unique cache key for each kbase module.
    # It is incremented whenever the kbase links are updated, thereby invalidating all cached keys.
    def cache_version
      RequestStore.store[:freshservice_kbase_cache_version] ||= BaseRedis.get_key(cache_key)
    end

    # Global Redis version cache key
    # @return [String] The cache key
    # @example
    #   cache_key
    #   # => "FRESHSERVICE_KBASE_HELPER_VERSION"
    #
    # This method is used to store the global cache version in Redis.
    def cache_key
      Redis::RedisKeys::FRESHSERVICE_KBASE_HELPER_VERSION
    end

    # Generate a unique cache key for each module
    # @param key [String] The key to generate the cache key for
    # @return [String] The cache key
    # @example
    #   entity_cached_key(key: 'email_configs')
    #   # => "1/email_configs"
    #
    # This method is used to generate a unique cache key for each module.
    # It is used to cache the kbase links for each module in Memcached.
    def entity_cached_key(key:)
      "#{cache_version}/#{key}"
    end

    # Fetch the kbase entry from Memcached or load it from the YAML file and cache it
    # @param key [String] The key to fetch the kbase entry for
    # @return [Hash] The kbase entry
    # @example
    #   fetch_one(key: 'email_configs')
    #   # => {
    #         "url" => "https://support.freshservice.com/a/solutions/articles/email-mailboxes",
    #         "custom_mailbox" => {
    #           "gmail" => {
    #             "url" => "https://support.freshservice.com/a/solutions/articles/custom-mailbox-gmail"
    #           }
    #         }
    #       }
    # @raise [RuntimeError] If the kbase entry is not found for the given key
    def fetch_one(key:, modifiers: [])
      cached_entry = MemcacheKeys.fetch(entity_cached_key(key: key)) do
        load_kbase_from_yaml[key]
      end
      raise "Kbase entry not found for key: #{key}" if cached_entry.nil? || !cached_entry.is_a?(Hash)
      cached_entry.dig(*modifiers) || raise("Kbase entry not found for key: #{key} with modifiers: #{modifiers}")
    end
  end
end
