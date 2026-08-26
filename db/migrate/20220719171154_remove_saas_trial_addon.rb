class RemoveSaasTrialAddon < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    saas_trial_addon = Subscription::Addon.find_by(name: "SaaS Management Trial")
    Subscription::PlanAddon.where({subscription_addon_id: saas_trial_addon.id}).delete_all
    saas_trial_addon.delete
  end

  def self.down
    insert_sql = "insert into subscription_addons (name, amount, renewal_period, addon_type, created_at, updated_at) values ('SaaS Management Trial', 0.00, 1, 2, CURRENT_TIMESTAMP(), CURRENT_TIMESTAMP())"
    ActiveRecord::Base.connection.execute(insert_sql)
    saas_trial_addon = Subscription::Addon.find_by(name: "SaaS Management Trial")
    SubscriptionPlan.find_by(name: 'Pro').addons << saas_trial_addon
    SubscriptionPlan.find_by(name: 'Enterprise').addons << saas_trial_addon
    SubscriptionPlan.find_by(name: 'Estate').addons << saas_trial_addon
    SubscriptionPlan.find_by(name: 'Forest').addons << saas_trial_addon
    SubscriptionPlan.find_by(name: 'EstateFeb2018').addons << saas_trial_addon
    SubscriptionPlan.find_by(name: 'ForestFeb2018').addons << saas_trial_addon
  end
end
