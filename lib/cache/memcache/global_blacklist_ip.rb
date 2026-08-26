module Cache::Memcache::GlobalBlacklistIp

	def blacklisted_ips
		@blacklisted_ips ||= begin
			key = MemcacheKeys::GLOBAL_BLACKLISTED_IPS
			MemcacheKeys.fetch(key) { GlobalBlacklistedIp.first }
		end
	end

	def clear_blacklisted_ip_cache
		key = MemcacheKeys::GLOBAL_BLACKLISTED_IPS
		MemcacheKeys.delete_from_cache key
	end

end