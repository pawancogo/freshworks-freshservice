# frozen_string_literal: true
module Trial
  module Helper
    module SubscriptionsHelper
      # i/p - [{:id=>"business_agents", :quantity=>10}]
      # o/p - {"business_agents"=>{:id=>"business_agents", :quantity=>10}}
      def addons_by_billing_ids(addons)
        addons&.index_by do |addon|
          regex = Ubx::Constants::ADDON_ID_REGEX if addon[:id]&.include?(Ubx::Constants::ADDON_ID_REGEX)
          regex = Ubx::Constants::GRANDFATHERING_ADDON_REGEX if addon[:id]&.include?(Ubx::Constants::GRANDFATHERING_ADDON_REGEX)
          if regex
            addon[:id].sub(/#{Regexp.escape("_#{regex}")}.*/m, '')
          else
            addon[:id]
          end
        end || {}
      end

      def subscription_object(options = {})
        {
          subscription: {
            addons: options.fetch(:addons, nil)
          }
        }
      end

      # i/p: ["business_agents"]
      def addons_entity(addons_ids)
        Subscription::Addon.fetch_addon(addons_ids)
      end

      def retrive_billing_addon_id(entity_id)
        Account.current.addons_from_cache.detect { |_key, addon| addon[:addon_object][:id] == entity_id }&.first
      end

      def subscription_trial_addon_entity(addon_billing_id)
        Account.current.subscription_trials.filter_by_trial_addons.where(entity_id: addons_entity(addon_billing_id).id).last
      end

      def addon_trial_expired?(addon_billing_id)
        Account.current.subscription_trials.expired_trial_addons.where(entity_id: addons_entity(addon_billing_id).id).exists?
      end

      def full_time_business_agents_ids
        Account.current.full_time_business_agents.ids
      end

      private

      def current_subscription
        Account.current.subscription
      end

      def enqueue_trial_expiry_reminder_notification
        scheduled_time = Trial::Constants::TRIAL_EXPIRY_REMINDER_LENGTH.days.from_now
        args = {method: 'enque_job'.freeze, id: Account.current.id , scheduled_time: scheduled_time.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: Account.current.id, email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:expiring], entity_id: addons_entity(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID).id, to_invoke: 'subscription_trials_notification'} }
        SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
      end

      def enqueue_rollback_subscription_trials(scheduled_time = Trial::Constants::TRIAL_PERIOD_LENGTH.days.from_now)
        args = { method: 'enque_job'.freeze, id: Account.current.id , scheduled_time: scheduled_time.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: Account.current.id, entity_id: addons_entity(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID).id, to_invoke: 'rollback_subscription_trials'} }
        SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
      end

      def dequeue_trial_expiry_reminder_notification
        args = { method: 'deque_job'.freeze, id: account.id, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: account.id, entity_id: entity_id, to_invoke: 'subscription_trials_notification'} }
        SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
      end
    end
  end
end
