# frozen_string_literal: true

module Cache
  module Memcache
    module AgentConfig
      # Will be used for all module types related to Dynamic UI.
      def module_preferences_from_cache
        @module_preferences_from_cache ||= begin
          key = MemcacheKeys.multi_key(:agent_module_prefs, account_id, id)
          MemcacheKeys.fetch_cas(key) do
            prefs = agent_configs.module_preferences
            prefs.each_with_object({}) do |pref, hash|
              raw = pref.config
              hash[pref.config_id] = raw.is_a?(String) ? JSON.parse(raw) : raw
            end
          end
        end
      end

      def clear_module_preferences_cache
        MemcacheKeys.clear_with_cas(MemcacheKeys.multi_key(:agent_module_prefs, account_id, id))
        remove_instance_variable(:@module_preferences_from_cache) if defined?(@module_preferences_from_cache)
      end
    end
  end
end
