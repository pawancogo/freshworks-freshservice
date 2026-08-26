# frozen_string_literal: true

module Workload::ClearAgentsCacheHelper

  def clear_agent_groups_from_cache
    version_key = DataVersion::Account.version_for(account_id: Account.current.id, entity: 'AgentGroup')
    cache_token = DataVersion::Account.api_cache_key(entity: 'AgentGroup')

    # To remove agents groups cache
    cached_response_key = MemcacheKeys.multi_key(cache_token, Account.current.id, "/api/_/bootstrap/agents_groups/#{I18n.locale}/#{version_key}")
    MemcacheKeys.delete_from_cache(cached_response_key)

    # To remove agents groups cache from service worker
    DataVersion::Account.set(account_id: Account.current.id, entity: 'AgentGroup')
  end
end
