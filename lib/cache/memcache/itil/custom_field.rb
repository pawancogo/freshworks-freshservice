module Cache::Memcache::Itil::CustomField
   [:change, :problem, :release].each do |model|	
   	define_method("clear_#{model}_fields_cache") do	
   		account_id = Account.current.id
   		
   		cache_token = Cache::Memcache::Itil::KeyConstants::MOD_FIELDS[model]
   		clear_for_key(cache_token, account_id)

   		cache_token = Cache::Memcache::Itil::KeyConstants::MOD_DROPDOWN_FIELDS[model]
   		clear_for_key(cache_token, account_id)

   		cache_token = Cache::Memcache::Itil::KeyConstants::MOD_NESTED_FIELDS[model]
   		clear_for_key(cache_token, account_id)

   		cache_token = Cache::Memcache::Itil::KeyConstants::MOD_DATE_FIELDS[model]
   		clear_for_key(cache_token, account_id)

      if model.eql?(:change)
        cache_token = Cache::Memcache::Itil::KeyConstants::MOD_MULTI_SELECT_FIELDS[model]
        clear_for_key(cache_token, account_id)
      end
      cache_token = Cache::Memcache::Itil::KeyConstants::ALL_MOD_FIELDS[model]
      clear_for_key(cache_token, account_id)
   	end
   end

   def clear_for_key(cache_token, account_id)
		MemcacheKeys.delete_from_cache(MemcacheKeys.key(cache_token, account_id))
	 end

	 def clear_change_planning_fields_cache
		 clear_for_key(:change_planning_fields, Account.current.id)
		end
		alias_method :clear_change_analysis_fields_cache, :clear_change_planning_fields_cache

end


