# frozen_string_literal: true
class SaasAppManagementTrialFeature < Features::Feature
  # TODO: notifying Flint about feature addition/removal should be handled here in callback.

  include Itil::OthersRedis

  validate :actual_feature_enabeld?, on: :create
  after_create :set_trial_data_drop_key
  after_destroy :remove_data

  private

  def actual_feature_enabeld?
    errors.add(:base, I18n.t('js_translations.saas_management.saas_management_already_enabled')) if account.features.saas_app_management?
  end

  def set_trial_data_drop_key
    date = (Date.today + Admin::SaasManagementHelper::SAAS_MANAGEMENT_TRIAL_PERIOD.days).to_time.to_i
    BaseRedis.set_others_sorted_key(Itil::RedisKeys::SAAS_ADDON_TRIAL_ACCOUNTS, date, account.id)
    remove_others_sorted_key(Itil::RedisKeys::SAAS_APP_MANAGEMENT_TRIAL_DATA_DROP, account.id)
    remove_others_sorted_key(Itil::RedisKeys::SAAS_APP_MANAGEMENT_DATA_DROP, account.id)
  end

  def remove_data
    account.set_data_drop_key(:saas_app_management_trial) unless account.features.saas_app_management?
  end
end
