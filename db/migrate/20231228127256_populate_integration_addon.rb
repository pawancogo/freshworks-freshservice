# frozen_string_literal: true
class PopulateIntegrationAddon < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    ActiveRecord::Base.connection.execute("
        INSERT INTO subscription_addons
          (name, amount, renewal_period, addon_type, created_at, updated_at) VALUES
          ('#{Subscription::Addon::INTEGRATION_ADDON}', 50.0, 1, 2, NOW(), NOW())
      ")

    new_addons = Subscription::Addon.where(name: [Subscription::Addon::INTEGRATION_ADDON])
    SubscriptionPlan.find_by_name("Pro").addons << new_addons
    SubscriptionPlan.find_by_name("Enterprise").addons << new_addons
  end

  def self.down
    new_addons = Subscription::Addon.where(name: [Subscription::Addon::INTEGRATION_ADDON]).ids
    Subscription::PlanAddon.where(["subscription_addon_id IN (?)",new_addons]).destroy_all
    ActiveRecord::Base.connection.execute("DELETE FROM subscription_addons where name IN ('Connector App Tasks')")
  end

end