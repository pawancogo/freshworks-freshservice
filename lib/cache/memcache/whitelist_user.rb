module Cache::Memcache::WhitelistUser

	def whitelist_users
		key = MemcacheKeys::WHITELISTED_USERS
		MemcacheKeys.fetch(key) {WhitelistUser.pluck(:user_id) }
	end

	def clear_whitelist_users_cache
		key = MemcacheKeys::WHITELISTED_USERS
		MemcacheKeys.delete_from_cache key
	end

end