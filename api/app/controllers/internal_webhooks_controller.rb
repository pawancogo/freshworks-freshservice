class InternalWebhooksController < MetalApiController

	include ::ApplicationConcern

	RATE_LIMIT_REACHED = 'tier_rate_limited'

	skip_before_action :set_default_locale

	before_action :validate_webhooks

	before_action :set_client_ip, :set_msg_id

	def custom_mailbox_lambda
		params[:messages].each do |message|
			if outgoing_email_failure?(message)
				SidekiqWorker.enqueue(OutgoingEmailEventProcessor, message)
			elsif custom_mailbox_failure?(message)
				SidekiqWorker.enqueue(CustomMailboxStatusProcessor, message)
			elsif mailbox_rate_limited?(message)
				SidekiqWorker.enqueue(MailboxRateLimitProcessor, message)
			end
		end
		head :ok
	end

	def spam_watcher
		SpamWatcher::MonitorAlerts.new(params).perform unless sumo_deprecated?
		head :ok
	end

	def haystack_spam_watcher
		SpamWatcher::MonitorAlerts.new(transform_haystack_payload).perform if sumo_deprecated?
		head :ok
	end

	private

	def validate_webhooks
		basic_auth_match = /Basic (.*)/.match(request.authorization)
		res = basic_auth_match.present? && basic_auth_match.length > 0 && Fdadmin::Authenticator.valid_internal_webhook_secret_key?(basic_auth_match[1])
		head :forbidden unless res
	end

	def outgoing_email_failure?(message)
		# to process only ticket outgoing email failure events
		message[:mail_type]&.casecmp?('OUTGOING') && EmailNotification::TICKET_EMAIL_NOTIFICATION_TYPES.value?(message[:email_type])
	end

	def custom_mailbox_failure?(message)
		(message[:mail_type]&.casecmp?('INCOMING') && message[:protocol_type]&.casecmp?('IMAP')) || (message[:mail_type]&.casecmp?('CUSTOM_SMTP') && message[:protocol_type]&.casecmp?('SMTP'))
	end

	def mailbox_rate_limited?(message)
		key = Redis::RedisKeys::EMAIL_FUP_RATE_LIMIT_NOTIFICATION % { account_id: message[:account_id], event: message[:event] }
		message[:event]&.casecmp?(RATE_LIMIT_REACHED) && !BaseRedis.key_exists?(key)
	end

	def sumo_deprecated?
		BaseRedis.key_exists?(Redis::RedisKeys::FS_SUMO_DEPRECATION)
	end

	def transform_haystack_payload
		alert_payload = params["alerts"].first["labels"]
		description = JSON.parse(params["alerts"].first["annotations"]["description"].gsub("\n", "").gsub("'", '"'))
		query_hash = alert_payload["query_key_fields"].split(",").zip(alert_payload["query_key"].split(",")).to_h
		{
			pod: alert_payload["region"],
			type: alert_payload["custom_type"],
			haystack_alert: true,
			results: [{
				"account_id": query_hash["a"],
				"user_id": query_hash["u"] || query_hash["usr"],
				"model_name": query_hash["m"],
				"parent_id": query_hash["p"],
				"ip": query_hash["ip"],
				"action": query_hash["acn"],
				"controller": query_hash["c"],
				"queue": query_hash["q"],
				"count": description["count"]
			}]
		}.with_indifferent_access
	end
end
