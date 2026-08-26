module Cache::Memcache::VaRule

	def clear_observer_rules_cache
		cache_token = Cache::Memcache::Itil::KeyConstants::RULE_TYPE_KEY_MAP[self.rule_type]
		MemcacheKeys.delete_from_cache(MemcacheKeys.key(cache_token, self.account_id))
	end

	def clear_api_webhook_rules_from_cache
		key = MemcacheKeys.key(:ticket_api_webhooks_rules, self.account_id)
		MemcacheKeys.delete_from_cache key
	end
end