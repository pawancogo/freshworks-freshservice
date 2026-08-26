# frozen_string_literal: true
class SpamWatcher::Analyser
	include Redis::RedisKeys
	extend ParserUtil

    MAX_TICKET_THRESHOLD = Rails.env.production? ? 50 : 1000
    MAX_EMAIL_USERS_THRESHOLD = 50

	def self.spam?(klass, account, args)
		begin
			tracker = klass.new(args)
			tracker.register
			if tracker.spammer?
				notify_type = :block_account
				BaseRedis::SpamWatcher.sadd(SPAM_EMAIL_ACCOUNTS, account.id) rescue (notify_type = :suspicious_account)# this blocks outgoing for the account
			elsif tracker.suspicious?
				notify_type = :suspicious_account
			end
			if(notify_type)
				notify(account, notify_type)
				tracker.refresh
			end
			tracker.spammer?
		rescue => e
   			NewRelic::Agent.notice_error(e, {account_id: account.id}.merge!(args))
   		end
	end

	def self.analyse_account(account)
		spam_watcher = BaseRedis::SpamWatcher
		blacklist, whitelist = spam_watcher.connection.pipelined do
	      spam_watcher.sismember?(SPAM_EMAIL_ACCOUNTS, account.id)
	      spam_watcher.sismember?(SPAM_WHITELISTED_ACCOUNTS, account.id)
	    end
	    consider = !(blacklist || whitelist)
		consider && (account.subscription_from_cache.trial? || account.subscription_from_cache.free?)
	end

	def self.limit_tracker(account, params)
		return unless account.created_at > 1.week.ago && analyse_account(account)
		spam_watcher = BaseRedis::SpamWatcher
		ticket_threshold = MemoizeUntil.day(:spam_analyser_tkt_threshold) { spam_watcher.get_key(TRIAL_ACCOUNT_MAX_TICKET_THRESHOLD) }
		ticket_threshold = MAX_TICKET_THRESHOLD if ticket_threshold.blank?
		key = DAILY_TICKET_COUNT % {account_id: account.id, date: Time.zone.today.to_s}
		count = spam_watcher.get_key(key)
		limit_crossed = count ? (count.to_i >= ticket_threshold.to_i) : false
		return unless limit_crossed
		Rails.logger.info "Blocking outgoing emails due to ticket create limit reached for account #{account.id}, count-#{count}, threshold-#{ticket_threshold}"
		spam_watcher.sadd(SPAM_EMAIL_ACCOUNTS, account.id)
		notify(account, :ticket_limit_crossed)
	end

	def self.increment_daily_ticket_count(account)
		return unless account.created_at > 1.week.ago && analyse_account(account)
		key = DAILY_TICKET_COUNT % {account_id: account.id, date: Time.zone.today.to_s}
		script = "
			local value = redis.call('INCR', KEYS[1])
			if( value == 1) then
				redis.call('EXPIRE', KEYS[1], ARGV[1])
			end
			return value"
		BaseRedis::SpamWatcher.connection.eval(script, [key], [1.day.to_i])
	end

	# increments the count of users created via email
	def self.increment_user_creation_count(account)
		key = DAILY_EMAIL_USER_COUNT % {account_id: account.id}
		script = "
			local value = redis.call('INCR', KEYS[1])
			if( value == 1) then
				redis.call('EXPIRE', KEYS[1], ARGV[1])
			end
			return value"
		BaseRedis::SpamWatcher.connection.eval(script, [key], [1.day.to_i])
	end

	# checks the user creation limit crossing the threshold
	def self.email_user_creation_tracker(account)
		return unless account.created_at > 1.day.ago && analyse_account(account)
		count = increment_user_creation_count(account)
		user_threshold = MemoizeUntil.day(:spam_analyser_users_email_threshold) { BaseRedis::SpamWatcher.get_key(TRIAL_ACCOUNT_MAX_USERS_EMAIL_THRESHOLD) }
		user_threshold = MAX_EMAIL_USERS_THRESHOLD if user_threshold.blank?
		limit_crossed = count ? (count.to_i >= user_threshold.to_i) : false
		return unless limit_crossed
		Rails.logger.info "Blocking outgoing emails due to user creation limit reached for account #{account.id}, count-#{count}, threshold-#{user_threshold}"
		BaseRedis::SpamWatcher.sadd(SPAM_EMAIL_ACCOUNTS, account.id)
		notify(account, :user_limit_crossed)
	end

	def self.check_spam_email_domain?(user_email)
		email_domain = parse_email_with_domain(user_email)[:domain]
		# Skip blocking the user if the email domain is whitelisted at account level
		account_whitelist_dmn_key = Redis::RedisKeys.key(:account_whitelisted_spam_domains, Account.current.id)
		return if BaseRedis::SpamWatcher.sismember?(account_whitelist_dmn_key, email_domain)
		blacklisted_domains = BaseRedis::SpamWatcher.smembers(Itil::RedisKeys::BLACKLISTED_SPAM_DOMAINS)
		return unless blacklisted_domains.any? { |dmn| email_domain.include?(dmn) }
		restricted_domains = BaseRedis::SpamWatcher.lrange(Itil::RedisKeys::RESTRICTED_SIGNUP_DOMAINS)
		is_restricted_domain = restricted_domains.any? { |dmn| email_domain.include?(dmn) }
		spam_email_exact_regex_value = MemoizeUntil.day(:spam_email_exact_regex) do
			BaseRedis::SpamWatcher.get_key(Redis::RedisKeys::SPAM_EMAIL_EXACT_REGEX_KEY)
		end
		spam_email_exact_match_regex = spam_email_exact_regex_value.present? ? Regexp.compile(spam_email_exact_regex_value, true) : AccountConstants::SPAM_EMAIL_EXACT_REGEX
		spam_regex_match = email_domain =~ spam_email_exact_match_regex
		spam_regex_match && (Freemail.free_or_disposable?(email_domain) || is_restricted_domain)
	end

	def self.global_cc_restriction(cc_emails, account)
		cc_email_size = cc_emails[:cc_emails].size
		fwd_email_size = cc_emails[:fwd_emails].size
		return unless (cc_email_size + fwd_email_size) > 20
		Rails.logger.info "Blocking outgoing emails due to global cc restriction for account #{account.id}, cc_email_count=#{cc_email_size} + fwd_email_count=#{fwd_email_size} > 20"
		BaseRedis::SpamWatcher.sadd(SPAM_EMAIL_ACCOUNTS, account.id)
		notify(account, :global_cc_restriction)
	end

	private

		def self.notify(account, action)
			GlobalSidekiqWorker.enqueue(NotifyBlockedOutgoing, {
			  action: action,
			  content_info: {
			    account_id: account.id,
			    full_domain: account.full_domain,
			    ticket_threshold: MAX_TICKET_THRESHOLD,
			    user_threshold: MAX_EMAIL_USERS_THRESHOLD
			  }
			})
		end
end
