module Cache::Memcache::WhitelistedIp
	
	include MemcacheKeys

	def clear_whitelisted_ip_cache
		# Clear portal-specific cache if portal_id is present
		portal_level_key = MemcacheKeys.multi_key(:portal_whitelisted_ip, account_id, portal_id)
		MemcacheKeys.delete_from_cache portal_level_key
		# Also clear account-level cache for backward compatibility
		acc_level_key = MemcacheKeys.key(:whitelisted_ip_fields, account_id)
		MemcacheKeys.delete_from_cache acc_level_key
	end

end