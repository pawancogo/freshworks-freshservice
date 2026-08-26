# frozen_string_literal: true

module Cache
  module Memcache
    module AiAgentChannelMappingCache
      extend ActiveSupport::Concern

      # Per-request memo to avoid duplicate Memcache/DB reads for the same key in one request.
      # Uses RequestStore (not a class ivar) so memo state is not shared across threads/requests.
      REQUEST_STORE_MEMO_KEY = :ai_agent_channel_mapping_fetch_memo

      module ClassMethods
        def active_agent_channel_instance_mapping_from_cache(account_id, channel_type, channel_instance_id)
          key = active_agent_channel_instance_mapping_key(account_id, channel_type, channel_instance_id)
          memo_hash = RequestStore.store[REQUEST_STORE_MEMO_KEY] ||= {}
          return memo_hash[key] if memo_hash.key?(key)

          memo_hash[key] = MemcacheKeys.fetch(key) do
            load_active_channel_mapping(account_id, channel_type, channel_instance_id)
          end
        end

        def active_mapping_exists_for_account_channel_from_cache?(account_id, channel_type)
          key = active_mapping_exists_for_account_channel_key(account_id, channel_type)
          memo_hash = RequestStore.store[REQUEST_STORE_MEMO_KEY] ||= {}
          return memo_hash[key] if memo_hash.key?(key)

          memo_hash[key] = MemcacheKeys.fetch(key) do
            load_active_mapping_exists_for_account_channel?(account_id, channel_type)
          end
        end

        def clear_active_agent_channel_instance_mapping_from_cache(account_id, channel_type, channel_instance_id)
          key = active_agent_channel_instance_mapping_key(account_id, channel_type, channel_instance_id)
          RequestStore.store[REQUEST_STORE_MEMO_KEY]&.delete(key)
          MemcacheKeys.delete_from_cache(key)
          clear_active_agent_channel_mapping_for_account_channel_from_cache(account_id, channel_type)
        end

        def clear_active_agent_channel_mapping_for_account_channel_from_cache(account_id, channel_type)
          key = active_mapping_exists_for_account_channel_key(account_id, channel_type)
          RequestStore.store[REQUEST_STORE_MEMO_KEY]&.delete(key)
          MemcacheKeys.delete_from_cache(key)
        end

        private

        def load_active_channel_mapping(account_id, channel_type, channel_instance_id)
          where(account_id: account_id, channel: channel_type, channel_instance_id: channel_instance_id)
            .active
            .joins(:ai_agent)
            .merge(::AiAgent.active)
            .includes(:ai_agent)
            .first
        end

        def load_active_mapping_exists_for_account_channel?(account_id, channel_type)
          where(account_id: account_id)
            .active
            .by_channel(channel_type)
            .joins(:ai_agent)
            .merge(::AiAgent.active)
            .exists?
        end

        def active_agent_channel_instance_mapping_key(account_id, channel_type, channel_instance_id)
          MemcacheKeys.key(
            :ai_agents_deployed_on_channel_instance,
            "#{account_id}:#{channel_type}:#{channel_instance_id}"
          )
        end

        def active_mapping_exists_for_account_channel_key(account_id, channel_type)
          MemcacheKeys.key(
            :ai_agent_active_mapping_any_for_channel,
            "#{account_id}:#{channel_type}"
          )
        end
      end
    end
  end
end
