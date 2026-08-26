# frozen_string_literal: true
class SaasAppManagementFeature < Features::Feature
  # TODO: notifying Flint about feature addition/removal should be handled here in callback.

  include Itil::OthersRedis

  after_create :remove_trial_addon_and_data_drop_keys
  after_destroy :remove_data

  private

  def remove_trial_addon_and_data_drop_keys
    account.features.saas_app_management_trial.destroy if account.features.saas_app_management_trial?
    remove_others_sorted_key(Itil::RedisKeys::SAAS_APP_MANAGEMENT_TRIAL_DATA_DROP, account.id)
    remove_others_sorted_key(Itil::RedisKeys::SAAS_APP_MANAGEMENT_DATA_DROP, account.id)
    remove_others_sorted_key(Redis::RedisKeys::SAAS_ADDON_TRIAL_ACCOUNTS, account.id)
  end

  def remove_data
    subscription = account.subscription
    subscription.clear_saas_info_key('saas_user_limit')
    subscription.save! rescue Rails.logger.error("Clearing SaaS user limit from subscription failed for account: #{account.id}")
    account.set_data_drop_key(:saas_app_management)
  end
end
