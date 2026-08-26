# frozen_string_literal: true
module Trial
  class SubscriptionTrialExpiryWorker < BaseWorker
    include Trial::Helper::SubscriptionsHelper
    sidekiq_options queue: :subscription_trials, retry: 2

    def perform(args)
      return unless Account.current.business_agent_addon_trial_feature_enabled?
      send_trial_expired_notification(args)
      addon_obj = Trial::Service::SubscriptionsService.new(action: :cancel, params: params_restructure(args[:entity_id]))
      addon_obj.cancel(Trial::Constants::TRIAL_STATUSES[:expired])
    end

    private

    def send_trial_expired_notification(params)
      args = { email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:expired], entity_id: params[:entity_id], buisness_agent_ids: full_time_business_agents_ids }
      SidekiqWorker.enqueue(Trial::AddonNotificationWorker, args)
    end

    def params_restructure(entity_id)
      {
        addons: [{ id: retrive_billing_addon_id(entity_id), subscription_addon_id: entity_id}.deep_stringify_keys!]
      }
    end
  end
end
