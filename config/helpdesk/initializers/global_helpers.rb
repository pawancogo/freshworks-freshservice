class Object

	BLACKLIST_METHODS = %w(eval instance_eval send __send__ public_send exit exit! abort system exec fork open sleep spawn syscall ` throw).to_set.freeze
	WARNING_METHODS = %w(raise fail).to_set.freeze

	# New method which blacklists some of the riskier methods. To be used instead of .send
	def safe_send(method_name, ...)
		if WARNING_METHODS.include?(method_name.to_s)
			Rails.logger.error "SecurityError: safe_send called with '#{method_name}'. Allowing execution. Stack: #{caller}"
		elsif BLACKLIST_METHODS.include?(method_name.to_s)
			Rails.logger.error "SecurityError: safe_send called with '#{method_name}'. Blocking execution. Stack: #{caller}"
			raise SecurityError
		end
		send(method_name, ...)
	end

	def asset_host_url
		@asset_host_url ||= begin
			$asset_sync_https_url.sample
		end
	end

	def newrelic_begin_rescue(params = nil)
		begin
			yield
		rescue => e
			params ||= {}
			params.merge!(account_id: Account.current.id) if Account.current
			NewRelic::Agent.notice_error(e, params)
			return
		end 
	end

	# newrelic block that supports/expects an ensure lambda/proc
	# to be executed if an exception is thrown.
	def newrelic_block_with_ensure(params = nil, ensure_block)
		begin
			yield
		rescue => e
			params ||= {}
			params.merge!(account_id: Account.current.id) if Account.current
			NewRelic::Agent.notice_error(e, params)
		ensure
			return ensure_block.()
		end
	end

	def boolean?
		!!self == self
	end
end

# to deep-freeze an Enumerable object like Hash,Array.. etc
# freezes Enumerables, String keys/values and literally everything else that can be frozen.
module Enumerable
	def deep_freeze
		obj = self
		obj.each do |iterator|
			case iterator
			when Enumerable
				iterator.deep_freeze
			when String
				iterator.freeze
			else
          # Symbol, Fixnum - already frozen
          # Note : we do not want to freeze Class yet.
        end
      end.freeze
    end
  end