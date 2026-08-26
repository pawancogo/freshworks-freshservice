module Cache::Memcache::FlexifieldDefEntry

	def clear_cache
    if flexifield_def.module == 'Ticket'
    	key = MemcacheKeys.key(:ticket_event_fields, self.account_id)
  		MemcacheKeys.delete_from_cache key
  		key = MemcacheKeys.key(:ticket_flexifields, self.account_id)
  		MemcacheKeys.delete_from_cache key
    end
	end
  

end