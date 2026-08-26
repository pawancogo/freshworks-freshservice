# frozen_string_literal: true
module SubscriptionTrialsHelper
  def create_addon_trial(addon_name, status)
    addon_trial = SubscriptionTrial.create(
      entity_id: Subscription::Addon.find_by(name: addon_name).id,
      entity_type: Trial::Constants::ENTITY_TYPE[:trial_addon],
      status: status,
      ends_at: Time.now.end_of_day.utc + Trial::Constants::TRIAL_PERIOD_LENGTH.days,
      account_id: @account.id
    )
    addon_trial.save!
    addon_trial
  end

  def create_sub_addon_mapping(addon_name, quantity: 10)
    subscription = @account.subscription
    addons_entity = Subscription::Addon.where(name: addon_name)
    sub_addon_mapping = Subscription::AddonMapping.create(
      subscription_id: subscription.id,
      subscription_addon_id: addons_entity.first.id,
      quantity: quantity,
      account_id: @account.id
    )
    sub_addon_mapping.save
    sub_addon_mapping
  end
end
