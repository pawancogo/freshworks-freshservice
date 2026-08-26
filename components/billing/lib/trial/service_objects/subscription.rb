# frozen_string_literal: true
module Trial
  module ServiceObjects
    class Subscription
      include Trial::Helper::SubscriptionsHelper
      attr_reader :entity_ids, :entity_type

      def initialize(entity_ids:, entity_type:)
        @entity_ids = entity_ids
        @entity_type = entity_type
      end

      def activate
        entity_ids.each do |entity_id|
          SubscriptionTrial.new.create_trial(entity_id, entity_type)
        end
      end

      def update(status = Trial::Constants::TRIAL_STATUSES[:expired])
        Account.current.subscription_trials.active_trial_addons.where(entity_id: entity_ids).find_each do |subscription_trial|
          subscription_trial.update_trial(status)
        end
      end

      def extend(days)
        Account.current.subscription_trials.active_trial_addons.where(entity_id: entity_ids).find_each do |subscription_trial|
          subscription_trial.update_trial(Trial::Constants::TRIAL_STATUSES[:active], subscription_trial.ends_at + days.days)
          enqueue_rollback_subscription_trials(subscription_trial.ends_at)
          enqueue_trial_expiry_reminder_notification if subscription_trial.days_left_till_trial_end > Trial::Constants::TRIAL_EXPIRY_REMINDER_LENGTH
        end
      end
    end
  end
end
