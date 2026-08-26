module Itil::OthersRedis

	include Redis::OthersRedis

	def get_others_hash_key(hash, key)
		newrelic_begin_rescue do
			$redis_others.hget(hash, key)
		end
	end

	def set_others_hash_key(hash, key, value, expires = 86400)
		newrelic_begin_rescue do
			$redis_others.hset(hash, key, value)
		end
	end

	#@Devs - Method duplicated in BaseRedis.
	def set_others_sorted_key(key,value,member)
		newrelic_begin_rescue do
			$redis_others.zadd(key,value,member)
		end
	end

	def get_others_sorted_key(key,start_value,end_value)
		newrelic_begin_rescue do
			$redis_others.zrangebyscore(key,start_value,end_value)
		end
	end

	def remove_others_sorted_key(key,member)
		newrelic_begin_rescue do
			$redis_others.zrem(key,member)
		end
	end

	def sorted_key_exists(key,member)
		newrelic_begin_rescue do
			$redis_others.zscore(key,member).present?
		end
	end

	def set_others_hash_keys(hash, key_vs_value)
		newrelic_begin_rescue do
			$redis_others.hmset(hash, *key_vs_value)
		end
	end

	def get_others_hash_keys(hash)
		newrelic_begin_rescue do
			$redis_others.hgetall(hash)
		end
	end

	def increment_others_hash_key(hash, key, step = 1)
		newrelic_begin_rescue do
			$redis_others.hincrby(hash, key, step.to_i) 
		end
	end

end