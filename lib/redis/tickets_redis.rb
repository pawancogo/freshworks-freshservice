# frozen_string_literal: true
module Redis::TicketsRedis
	def get_tickets_redis_key key
		newrelic_begin_rescue { $redis_tickets.get(key) }
	end

	def set_tickets_redis_key(key, value, expires = 86400)
		newrelic_begin_rescue do
			expires ? $redis_tickets.set(key, value, { ex: expires }) : $redis_tickets.set(key, value)
	  	end
	end

	def get_tickets_redis_expiry(key)
		newrelic_begin_rescue { $redis_tickets.ttl(key) }
	end

	def remove_tickets_redis_key key
		newrelic_begin_rescue { $redis_tickets.del(key) }
	end

  def increment_tickets_redis_key(key, value = 1)
	  newrelic_begin_rescue { $redis_tickets.INCRBY(key, value.to_i) }
  end

	def tickets_list_push(key,values,direction = 'right', expires = 3600)
			command = direction == 'right' ? 'rpush' : 'lpush'
			$redis_tickets.public_send(command, key, values) if values.present?
			$redis_tickets.expire(key,expires) if expires
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      return
	end

	def ticket_list_members(key)
		count = 0
    tries = 3
    begin
			length = $redis_tickets.llen(key)
			$redis_tickets.lrange(key,0,length - 1)
	  rescue Exception => e
	  	NewRelic::Agent.notice_error(e,{:key => key, 
        :value => length,
        :description => "Redis issue",
        :count => count})
      if count<tries
          count += 1
          retry
      end
	  end
	end

	def publish_to_tickets_channel channel, message
		newrelic_begin_rescue do
	  	return $redis_tickets.publish(channel, message)
	  end
	end

end
