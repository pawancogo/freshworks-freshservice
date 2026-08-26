# frozen_string_literal: true
class PopulateEsmAddons < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    query = "INSERT INTO subscription_addons (name, amount, renewal_period, addon_type, created_at, updated_at) VALUES ('Business Agents', 39.00, 1, 2, NOW(), NOW())"
    ActiveRecord::Base.connection.execute(query)
    esm_addon = Subscription::Addon.where(name: ["Business Agents"])
    SubscriptionPlan.find_by(name: "Pro").addons << esm_addon
    SubscriptionPlan.find_by(name: "Enterprise").addons << esm_addon
  end

  def self.down
  	esm_addon = Subscription::Addon.find_by(name: ["Business Agents"] )
    Subscription::PlanAddon.where(subscription_addon_id: esm_addon.id).destroy_all
    esm_addon.destroy
  end
end
