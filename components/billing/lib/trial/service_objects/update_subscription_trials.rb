# frozen_string_literal:true
module Trial
  module ServiceObjects
    class UpdateSubscriptionTrials
      include Trial::Helper::SubscriptionsHelper
      attr_reader :params

      def initialize(subscription: Account.current.subscription, params: {})
        @params = params
        @subscription = subscription
      end

      def process
        return response unless trial_addons_updated.any?
        update_subscription_trials
        remove_ba_addon_feature
        current_account.clear_trial_addons_from_cache
        response
      end

      private

      def trial_addons
        @trial_addons ||= current_account.trial_addons_from_cache
      end

      def non_supported_trial_addons
        @non_supported_trial_addons ||= trial_addons - applicable_plan_trial_addons
      end

      def purchased_addons
        @purchased_addons ||= trial_addons & params[:applicable_plan_addons]
      end

      def trial_addons_updated
        @trial_addons_updated ||= non_supported_trial_addons + purchased_addons
      end

      def update_subscription_trials
        Trial::ServiceObjects::Subscription.new(entity_ids: trial_addons_ids, entity_type: Trial::Constants::ENTITY_TYPE[:trial_addon]).update(Trial::Constants::TRIAL_STATUSES[:cancelled])
      end

      def remove_ba_addon_feature
        current_account.remove_feature(:business_agent_addon_trial) if trial_addons_updated.any? { |addon| addon.name == 'Business Agents' }
      end

      def trial_addons_ids
        trial_addons_updated.map(&:id)
      end

      def applicable_plan_trial_addons
        @subscription.applicable_addons(trial_addons, current_subscription.subscription_plan)
      end

      def current_account
        @current_account ||= Account.current
      end

      def response
        {
          trial_addons_cancelled: trial_addons_updated
        }
      end
    end
  end
end
