# frozen_string_literal: true
module Billing::Handler::Entities
  class SubscriptionPlan
    class << self
      def downgrade?(config_hash, subscription)
        config_hash[:subscription_plan_id] < subscription.plan_id || config_hash[:billing_cycle] < subscription.renewal_period
      end

      def billing_cycle(subscription_changes)
        subscription_changes.dig(:billing_period)
      end

      def subscription_plan_id(subscription_changes)
        ::SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[subscription_changes.dig(:plan_id).split('_')[0].to_sym]
      end
    end
  end
end
