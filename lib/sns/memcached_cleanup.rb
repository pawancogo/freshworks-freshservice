require 'net/telnet'

class Sns::MemcachedCleanup

	attr_reader :memcache,:current_time,:stats_before_cleanup,:alarm_details
	Metrics = [:bytes,:curr_items]

	def initialize(args)
		args.symbolize_keys!
		@alarm_details = args[:alarm_details].symbolize_keys!
		@current_time = Time.now
	end

	def perform
        ::MEMCACHE_SERVERS.each do |server|
            @memcache = Net::Telnet::new("Host" => server, "Port" => 11211)
            @stats_before_cleanup = get_stats
    		cleanup_memcached
    		end_time = Time.now
    		stats_after_cleanup = get_stats
    		send_stats_email(stats_before_cleanup,stats_after_cleanup,server,current_time,end_time)
    		memcache.close
        end
	end


private

	def json_decode body
	  ActiveSupport::JSON.decode(body).symbolize_keys!
	end

	def alarm_message
		json_decode(alarm_details[:Message])
	end

	def all_stats
		all_stats = execute_command("stats").scan(/STAT (.+?) (\d+)$/)
		Hash[all_stats].symbolize_keys!
	end

	def get_stats
		stats = all_stats
		Metrics.inject({}) do |hash,metric_name| 
			hash[metric_name] = stats[metric_name]
			hash
		end
	end

	def execute_command(string,match=/^END/)
		#wrapper for executing memcached commands
		memcache.cmd("String" => string, "Match" => match)
	end

	def slabs
		#returns array like ["1","2","3"..] which are slab ids.
		execute_command("stats items").scan(/STAT items:(\d+):/).flatten(1).uniq
	end

	def cache_details slab_id
		#gives array of the form [["itilchat:views/123", "18794", "1402719728"], ["staging:views/13443", "18789", "1402719728"], ["staging:views/21323", "17564", "1402719728"]]
		#first_element is key, second is size in bytes, third is expiry timestamp
		stats_cachedump = "stats cachedump #{slab_id} 0" #this will list all keys in the slab
		execute_command(stats_cachedump).scan(/^ITEM (.+?) \[(\d+) b; (\d+) s\]$/)
	end

	def delete_from_cache(key)
		execute_command("delete #{key}",/(.+)?/)
	end

	def cleanup_memcached
		slabs.each do |slab_id|
			cache_details(slab_id).each do |detail| #loops thrrough each key in a slab
				(key,size,expiry) = detail
				delete_from_cache(key) if expiry.to_i <= current_time.to_i
			end
		end
	end

	def send_stats_email(stats_before_cleanup,stats_after_cleanup,node_id,start_time,end_time)
		FreshdeskErrorsMailer.memcached_cleanup_alert(
	      {
	        :subject          => "Memcached Cleanup Stats",
	        :additional_info  => {
	          :stats_before_cleanup  => stats_before_cleanup,
	          :stats_after_cleanup  => stats_after_cleanup,
	          :node_id => node_id,
	          :start_time => start_time,
	          :end_time => end_time
	        }
	      }
	    ).deliver_custom
	end
end
