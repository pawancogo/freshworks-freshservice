module Cache::Memcache::Itil::ItilStatus

	def clear_status_cache(mod, account_id)
		Account.current.global_workspace_from_cache.send("clear_#{mod}_status_values_from_cache")
		key = send("#{mod}_status_names_memcache_key", account_id)
		MemcacheKeys.delete_from_cache(key)
	end

	def clear_workspace_statuses_cache(mod)
		Account.current.workspaces_from_cache.each do |workspace|
	      workspace.safe_send("clear_#{mod}_status_values_from_cache")
	    end
	end

	def itil_status_names_from_cache(account, mod, workspace  = nil)
		statuses = get_status_from_cache(account, mod, workspace)
		default_statuses = Itil.const_get("#{mod.titleize}Constants")::DEFAULT_STATUSES
		statuses.map {|st| [translate_status_name(mod, st, default_statuses), st.status_id]}
	end

	def itil_status_names_as_hash_from_cache(account, mod, workspace = nil, unescape_html = false)
		statuses = get_status_from_cache(account, mod, workspace)
		default_statuses = Itil.const_get("#{mod.titleize}Constants")::DEFAULT_STATUSES
		statuses.each_with_object({}) { |obj, hsh| hsh[obj.status_id] = translate_status_name(mod, obj, default_statuses, true, unescape_html) }
	end

	def itil_status_from_cache_by_id_value(account, mod, unescape_html = false, private_api = false)
		statuses = get_status_from_cache(account, mod)
		default_statuses = Itil.const_get("#{mod.titleize}Constants")::DEFAULT_STATUSES
		statuses.each_with_object([]) do |obj, arr|
			status_hash = { id: obj.status_id, value: translate_status_name(mod, obj, default_statuses, true, unescape_html), internal_id: obj.id }
			status_hash[:sla_timer] = obj.sla_timer if private_api && mod.in?(%w[change problem]) && Account.current.safe_send(mod + "_sla_policy_enabled?") # change_sla_policy_enabled? || problem_sla_policy_enabled?
			arr.push(status_hash)
		end
	end

	def itil_status_api_names_as_hash_from_cache(account, mod, workspace = nil)
		statuses = get_status_from_cache(account, mod, workspace)
		statuses.each_with_object({}) { |obj, hsh| hsh[obj.status_id] = obj.api_name }
	end

	def itil_status_ids(account,mod)
		get_status_from_cache(account,mod).map(&:status_id)
	end

	def get_status_from_cache(account, mod, workspace = nil)
		# to-do  removed esm check since enable disable is not present for status
		key = send("#{mod}_status_names_memcache_key", account.id)
		# memcache - marshal dump issue with serializing associations
		MemcacheKeys.fetch(key) { where(account_id: account.id).public_send("#{mod}_statuses").visible.to_a }
	end

	private

		def problem_status_names_memcache_key(account_id)
			MemcacheKeys.key(:problem_statuses, account_id)
		end

		def change_status_names_memcache_key(account_id)
			MemcacheKeys.key(:change_statuses, account_id)
		end

		def release_status_names_memcache_key(account_id)
			MemcacheKeys.key(:release_statuses, account_id)
		end

end