class GlobalBlacklistedIp < ActiveRecord::Base
  not_sharded
  include Redis::RedisKeys
  self.primary_key = :id

	include Cache::Memcache::GlobalBlacklistIp

  attr_accessor :difference_ip

	serialize :ip_list, Array
	after_commit :clear_blacklisted_ip_cache
	after_update :save_to_redis, :remove_from_whitelisted_ips
	validate :valid_ips?

  def valid_ips?
  	return if ip_list.blank?
    difference = ip_list - ip_list_was
    if difference.present?
      @difference_ip = {ip: difference.last, action: :add}
    else
      difference = ip_list_was - ip_list
      @difference_ip = {ip: difference.last, action: :remove} if difference.present?
    end
    if difference_ip && difference_ip[:action] == :add && !(valid_ipv4_address?(difference_ip[:ip]) || valid_ipv6_address?(difference_ip[:ip]) || valid_cidr?(difference_ip[:ip]))
			errors.add(:base, "Invalid IPAddress")
    end
    errors.add(:base, "Already blacklisted") unless difference_ip
	end

	def save_to_redis
    if difference_ip
      case difference_ip[:action]
        when :add
          operation = :sadd
        when :remove
          operation = :srem
      end
      perform_redis_op(difference_ip[:ip], operation, difference_ip[:action].to_s) if operation
    end
	end

  def perform_redis_op(ip, operation, action)
    message_hash = { :value => ip, :action => action, :blocktype => Redis::RedisKeys::BLACKLIST_TYPE[:ip]}
    begin
      $rate_limit.send(operation, Redis::RedisKeys::HAPROXY_IP_BLACKLIST_KEY, ip)
      $rate_limit.publish(Redis::RedisKeys::HAPROXY_IP_BLACKLIST_CHANNEL, message_hash.to_json)
    rescue Exception => e
      Rails.logger.error("Exception Adding IP to the HAProxy blacklist ::::: #{e}")
      NewRelic::Agent.notice_error(e)
    end
  end

	def valid_ipv4_address? ip
		IPAddress.valid_ipv4?(ip)
	end

	def valid_ipv6_address? ip
		IPAddress.valid_ipv6?(ip)
  end

  # Sometimes we're receiving spam from similar IPs in a network and blacklisting single IP
  # is not enough. Hence we have introduced the option to blacklist a CIDR too. This option
  # must be used with caution and only when spammers are using IPs from same network a lot.

  def valid_cidr?(ip)
    begin
      IPAddr.new ip
      true
    rescue IPAddr::InvalidAddressError
      false
    end
  end

  def self.add_to_whitelist(ip)
    BaseRedis.sadd(GLOBAL_WHITELISTED_IPS, ip)
  end

  def self.whitelisted_ip?(ip)
    BaseRedis.sismember?(GLOBAL_WHITELISTED_IPS, ip)
  end

  def self.remove_from_whitelist(ip)
    BaseRedis.srem(GLOBAL_WHITELISTED_IPS, ip)
  end

  def self.all_whitelisted_ips
    BaseRedis.smembers(GLOBAL_WHITELISTED_IPS)
  end

private

  def remove_from_whitelisted_ips
    GlobalBlacklistedIp.remove_from_whitelist(difference_ip[:ip]) if difference_ip && difference_ip[:action] == :add && GlobalBlacklistedIp.whitelisted_ip?(difference_ip[:ip])
  end

end