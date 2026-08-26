class PopulateEssentialsPlanAddons < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    essential_add_ons = Subscription::Addon.where(name: [Subscription::Addon::INTEGRATION_ADDON, 'Freddy Copilot'])

    essentials_plan = SubscriptionPlan.find_by(name: "Essentials")
    essential_add_ons.each do |add_on|
      essentials_plan.addons << add_on
    end
  end

  def self.down
    essentials_plan = SubscriptionPlan.find_by(name: "Essentials")
    essential_add_on_ids = Subscription::Addon.where(name: [Subscription::Addon::INTEGRATION_ADDON, 'Freddy Copilot']).pluck(:id)
    Subscription::PlanAddon.where(subscription_addon_id: essential_add_on_ids, subscription_plan_id: essentials_plan.id).destroy_all
  end
end