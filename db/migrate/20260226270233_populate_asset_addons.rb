# frozen_string_literal: true
class PopulateAssetAddons < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    ActiveRecord::Base.connection.execute('
        INSERT INTO subscription_addons
          (name, amount, renewal_period, addon_type, created_at, updated_at) VALUES
          ("Freshservice IT Infra Mgmt Growth", 1356600.0, 1, 2, NOW(), NOW()),
          ("Freshservice IT Infra Mgmt Pro", 1899300.0, 1, 2, NOW(), NOW()),
          ("Freshservice IT Infra Mgmt Enterprise", 3798500.0, 1, 2, NOW(), NOW())
      ')

    new_addons = Subscription::Addon.where(name: ['Freshservice IT Infra Mgmt Growth', 'Freshservice IT Infra Mgmt Pro', 'Freshservice IT Infra Mgmt Enterprise'])
    SubscriptionPlan.find_by_name("Growth").addons << new_addons
    SubscriptionPlan.find_by_name("Pro").addons << new_addons
    SubscriptionPlan.find_by_name("Enterprise").addons << new_addons
  end

  def self.down
    new_addons = Subscription::Addon.where(name: ['Freshservice IT Infra Mgmt Growth', 'Freshservice IT Infra Mgmt Pro', 'Freshservice IT Infra Mgmt Enterprise'])
    Subscription::PlanAddon.where(["subscription_addon_id IN (?)", new_addons.map(&:id)]).destroy_all
    new_addons.destroy_all
  end

end