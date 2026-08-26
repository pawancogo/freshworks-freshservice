# frozen_string_literal: true
class PopulateFreddyGrandfatheringAddons < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    ActiveRecord::Base.connection.execute('
        INSERT INTO subscription_addons
          (name, amount, renewal_period, addon_type, created_at, updated_at) VALUES
          ("Freddy Freshservice Enterprise", 0.0, 1, 1, NOW(), NOW()),
          ("Freddy Freshservice Pro", 0.0, 1, 1, NOW(), NOW())
      ')

    new_pro_addons = Subscription::Addon.where(name: ['Freddy Freshservice Pro'])
    SubscriptionPlan.find_by_name("Pro").addons << new_pro_addons
    
    new_ent_addons = Subscription::Addon.where(name: ['Freddy Freshservice Enterprise'])
    SubscriptionPlan.find_by_name("Enterprise").addons << new_ent_addons
  end

  def self.down
    new_addons = Subscription::Addon.where(name: ['Freddy Freshservice Enterprise', 'Freddy Freshservice Pro'])
    Subscription::PlanAddon.where(["subscription_addon_id IN (?)", new_addons.map(&:id)]).destroy_all
    ActiveRecord::Base.connection.execute("DELETE FROM subscription_addons where name IN ('Freddy Freshservice Enterprise', 'Freddy Freshservice Pro')")
  end

end
