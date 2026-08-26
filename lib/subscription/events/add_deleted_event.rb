class Subscription::Events::AddDeletedEvent
	extend Resque::AroundPerform

	include Subscription::Events::CalculateRevenue

	@queue = "events_queue"

	class << self

		def perform(args)
			account = Account.current
			subscription = account.subscription

			event_attributes = subscription_info(subscription).merge(deleted_event_info(subscription))
			account.subscription_events.create(event_attributes)
		end

	private

		def subscription_info(subscription) 
			SUBCRIPTION_INFO.inject({}) { |h, (k, v)| h[k] = subscription[v]; h }
		end

		def deleted_event_info(subscription)
			{
				:code => CODES[:deleted],
				:cmrr => subscription.cmrr
			}
		end

	end
end