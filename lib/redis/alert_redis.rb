module Redis::AlertRedis
	def get_others_redis_key key
		newrelic_begin_rescue { $redis_alerts.get(key) }
	end

	def set_others_redis_key(key, value, expires = 86400)
		newrelic_begin_rescue do
			$redis_alerts.set(key, value)
			$redis_alerts.expire(key,expires)
	  end
	end
   
	def set_others_redis_with_expiry(key, value, options)
		newrelic_begin_rescue { $redis_alerts.set(key, value, options) }
	end

	def remove_others_redis_key key
		newrelic_begin_rescue { $redis_alerts.del(key) }
	end

	def exists?(key)
		newrelic_begin_rescue { $redis_alerts.exists(key) }
	end

	def is_alerts_redis_sismember?(key, value)
		newrelic_begin_rescue { $redis_alerts.sismember(key, value) }
	end

	def alerts_redis_smembers(key)
		newrelic_begin_rescue { $redis_alerts.smembers(key) }
	end
end
