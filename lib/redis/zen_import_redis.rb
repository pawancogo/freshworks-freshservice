#this module used only for imports/ since we are using BaseRedis based approach, this module can be removed
module Redis::ZenImportRedis

	def remove_zen_import_redis_key key
		newrelic_begin_rescue { $redis_alerts.del(key) }
	end

	def get_zen_import_hash_value(hash, key)
		newrelic_begin_rescue { $redis_alerts.hget(hash, key) }
	end

	def add_to_zen_import_hash(hash, key, value)
		newrelic_begin_rescue { $redis_alerts.hset(hash, key, value) }
	end

	def incr_queue_count_hash(hash, key, value = 1)
		newrelic_begin_rescue { $redis_alerts.hincrby(hash, key, value.to_i) }
	end

	def get_full_hash(hash)
		newrelic_begin_rescue { $redis_alerts.hgetall(hash) }
	end

end
