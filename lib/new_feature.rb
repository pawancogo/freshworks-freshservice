class NewFeature

	attr_accessor :key, :switch, :switch_key, :duration

	def initialize(key,dur=:week)
		@key = key
		@switch = false
		@switch_key = "#{key}_switch"
		@duration = dur
	end

	def get
		return fetch unless switch
		memoize
	end

	def store!(val)
		return memoize if switch || fetch
		set_in_redis(val)
		flip!
		get
	end

	def clear
		@switch = false
		MemoizeUntil.clear_now_for(:week, key)
		$redis_others.del(key)
		$redis_others.del(switch_key)
	end

	private

	def fetch
		val, sw = get_from_redis
		return val unless sw
		flip!
		memoize(val)
	end

	def flip!
		@switch = true
	end

	def memoize(val=nil)
		MemoizeUntil.public_send(duration, key) {
			val || get_from_redis.first
		}
	end

	def get_from_redis
		newrelic_begin_rescue {
			$redis_others.mget(key, switch_key)
		}
	end

	def set_in_redis(val)
		Rails.logger.info "setting new feature(#{key}) account_id #{val}"

		newrelic_begin_rescue {
			$redis_others.set(key, val)
			$redis_others.set(switch_key, true)
		}
	end

end