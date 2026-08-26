module Va::Webhook::ThrottlerUtil

	THROTTLE_EVERY = 1.hour.to_i
	THROTTLE_LIMIT = 3000
	WEBHOOK_FAILURE_EXPIRY = 1.hour.to_i
	WEBHOOK_ERROR_LIMIT = 100

	private

		def key
			Redis::RedisKeys::WEBHOOK_THROTTLER % {:account_id => Account.current.id}
		end

		def failure_count_key(node_id)
			Redis::RedisKeys::WEBHOOK_FAILURE_COUNT % { account_id: Account.current.id, node_id: node_id }
		end
		
		def notify_failure(args)
			return unless args[:rule_id].present?
			current_account = Account.current
			executing_rule = current_account.all_workflows.find(args[:rule_id])
			if executing_rule
				email_list =  Account.current.notification_emails
				UserNotifier.send_with_sidekiq(:notify_webhook_failure, current_account, email_list, rule_details(executing_rule), args[:params]["domain"])
			end
		end

		def rule_details executing_rule
			rule_type = nil
			module_id = executing_rule.module_id
			if module_id == Workflow::WF_MODULES_LIST["configitem"]
				rule_type = :asset
			else
				rule_type = Workflow::WF_MODULES_LIST_INVERTED[module_id].to_sym
			end
      		link = Rails.application.routes.url_helpers.safe_send("edit_admin_#{rule_type}_automator_url", executing_rule.id, host: Account.current.host, protocol: Account.current.url_protocol)
      		{
      			name: executing_rule.name,
      			link: link
      		}
    	end

end