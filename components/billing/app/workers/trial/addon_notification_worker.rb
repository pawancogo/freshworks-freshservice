# frozen_string_literal: true
module Trial
  class AddonNotificationWorker < BaseWorker
    include Trial::Helper::SubscriptionsHelper
    sidekiq_options queue: :subscription_trials

    def perform(args)
      args[:addon_id] = fetch_addon_id(args[:entity_id])
      args[:email_action] = args[:email_action].to_sym
      args[:business_agents] = collect_business_agents(args[:buisness_agent_ids])
      Trial::AddonEmailConstants::ACTION_HANDLERS[args[:addon_id]][args[:email_action]].each do |email_type|
        AddonMailer.send_notification(args, email_type).deliver_custom
      end
    end

    private

    def fetch_addon_id(addon_id)
      retrive_billing_addon_id(addon_id) || Subscription::Addon.find_by(id: addon_id).billing_addon_id
    end

    def collect_business_agents(buisness_agent_ids)
      return [] if buisness_agent_ids.blank?
      Account.current.all_agents_from_cache.select { |agent| buisness_agent_ids.include?(agent.id) }
    end
  end
end
