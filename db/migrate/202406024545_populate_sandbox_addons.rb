class PopulateSandboxAddons < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    new_addons = Subscription::Addon.where(name: ['Sandbox'])
    plan_id = SubscriptionPlan.find_by_name('Estate')&.id
    SubscriptionPlan.find_by_name("Enterprise").addons << new_addons
    Subscription::PlanAddon.where(["subscription_addon_id IN (?) and subscription_plan_id = (?)", new_addons.map(&:id), plan_id]).destroy_all
  end

  def self.down
    new_addons = Subscription::Addon.where(name: ['Sandbox'])
    SubscriptionPlan.find_by_name("Estate").addons << new_addons
    plan_id =  SubscriptionPlan.find_by_name('Enterprise')&.id
    Subscription::PlanAddon.where(["subscription_addon_id IN (?) and subscription_plan_id = (?)", new_addons.map(&:id), plan_id]).destroy_all
  end
end