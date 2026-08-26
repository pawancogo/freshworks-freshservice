class Subscription::Events::AddEvents < BaseWorker

  include Subscription::Events::AssignEventCode
  include Subscription::Events::CalculateRevenue
  include Subscription::Events::Constants
  
  sidekiq_options queue: :events

    def perform(args)
      args.symbolize_keys!
      subscription = Subscription.find(args[:subscription_id])
      old_subscription = args[:subscription_hash].symbolize_keys!
      old_subscription[:amount] = old_subscription[:amount].to_f if old_subscription
      event_attributes = assign_event_attributes(subscription, old_subscription)
      # Adding events except trial to trial change
      SubscriptionEvent.add_event(subscription.account, event_attributes) if event_attributes[:code]
    end

    private

      def assign_event_attributes(subscription, old_subscription) 
        attributes = subscription_info(subscription)
        attributes[:code] = assign_code(subscription, old_subscription)
        attributes[:code].blank? ? attributes :
              attributes.merge(revenue_info(subscription, old_subscription, attributes[:code]))
      end
      
      def subscription_info(subscription) 
        SUBCRIPTION_INFO.inject({}) { |h, (k, v)| h[k] = subscription[v]; h }
      end

      def revenue_info(subscription, old_subscription, code)
        {
          :revenue_type => revenue_type(code),
          :cmrr => calculate_cmrr(subscription, old_subscription, code)
        }
      end
end
