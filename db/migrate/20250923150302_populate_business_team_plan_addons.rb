class PopulateBusinessTeamPlanAddons < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    businessteam_add_ons = Subscription::Addon.where(name: [Subscription::Addon::INTEGRATION_ADDON, 'Freddy Copilot'])
    businessteam_plan = SubscriptionPlan.find_by(name: "BusinessTeamPro")
    businessteam_add_ons.each do |add_on|
      businessteam_plan.addons << add_on
    end
  end

  def self.down
    businessteam_plan = SubscriptionPlan.find_by(name: "BusinessTeamPro")
    businessteam_add_ons = Subscription::Addon.where(name: [Subscription::Addon::INTEGRATION_ADDON, 'Freddy Copilot']).pluck(:id)
    Subscription::PlanAddon.where(subscription_addon_id: businessteam_add_ons, subscription_plan_id: businessteam_plan.id).destroy_all
  end
end