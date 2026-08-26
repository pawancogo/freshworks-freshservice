# frozen_string_literal: true
module Admin
  module SaasManagementHelper
  SAAS_MANAGEMENT_TRIAL_PERIOD = 21

  NATIVE_APP_CONFIG = {
    azure_ad: {
      name: 'AZURE',
      url: '/integrations/azure_ad_accounts',
      imageUrl: '/images/saas_management/azure.svg',
      caption: 'Sync all the applications in your Azure account and the users assigned to these apps to Freshservice'
    },
    gsuite: {
      name: 'GSUITE',
      url: '/integrations/gsuite_accounts',
      imageUrl: '/images/saas_management/gsuite.svg',
      caption: 'Sync all the applications in your G Suite account and the users assigned to these apps to Freshservice'
    },
    okta: {
      name: 'OKTA',
      url: '/integrations/okta_accounts',
      imageUrl: '/images/saas_management/okta.svg',
      caption: 'Sync all the applications in your Okta account and the users assigned to these apps to Freshservice'
  }}.freeze # maintain same order as in saas_native_apps app_ids in marketplace.yml

  def trial_expiry_content(remaining_days)
    if remaining_days == 0
      [I18n.t('js_translations.saas_management.banner_content.trail_expire_today'), 'warning']
    elsif remaining_days > 10
      [I18n.t('js_translations.saas_management.banner_content.trial_expires_in', no_of_days: pluralize(remaining_days, I18n.t('trial_day'))), 'info']
    else
      [I18n.t('js_translations.saas_management.banner_content.trail_expire_within_10_days', no_of_days: pluralize(remaining_days, I18n.t('trial_day'))), 'warning']
    end
  end

  def enable_saas_content
    if trial_account?
      [I18n.t('js_translations.saas_management.banner_content.fs_trial_message'), 'info']
    elsif used_saas_trial_addon?
      [I18n.t('js_translations.saas_management.banner_content.trial_expired'), 'error']
    end
  end

  def trial_account?
    current_account.subscription_from_cache.trial?
  end

  def used_saas_trial_addon?
    current_account.subscription_from_cache.trialed_saas_management || false
  end

  def trial_enabled?
    current_account.features.saas_app_management_trial? && !saas_feature_enabled?
  end

  def saas_feature_enabled?
    current_account.features.saas_app_management?
  end

  def trial_remaining_days
    trial_created = current_account.features.saas_app_management_trial.created_at
    trial_updated = current_account.features.saas_app_management_trial.updated_at
    ratio = (trial_created == trial_updated) ? 1 : (((trial_updated - trial_created).to_i / SAAS_MANAGEMENT_TRIAL_PERIOD.days) + 2) # Feature updated_at will be changed if trial is extended via devops BOT script
    trial_end = trial_created.advance(days: ratio * SAAS_MANAGEMENT_TRIAL_PERIOD)
    (trial_end - Time.zone.now).to_i / 1.day
  end

  def get_installed_native_apps
    installed_native_apps_config = []
    installed_apps = query_installed_native_apps
    installed_apps.each do |app|
      app_config = NATIVE_APP_CONFIG[app.to_sym]
      app_config[:caption] = app_config[:caption].truncate(59) # to display only 59 characters
      installed_native_apps_config << app_config
    end
    installed_native_apps_config.to_json
  end

  def saas_enabled_mkp_apps # returns a hash with keys as app_ids and values as true/false corresponding to saas_discovery enabled or disabled for the app {app_id => true/false}
    installed_mkp_apps = installed_mkp_apps(:integrations_list)
    saas_enabled_apps = {}
    installed_mkp_apps[:installed_mkp_apps]&.each do |app|
      app_configs = app[:installation_details]['configs']
      saas_enabled_apps[app[:installation_details]['extension_id']] = app_configs['storeData'].any? { |data| data['saas_enabled'] == true } if app_configs&.[]('storeData')&.[](0)&.key?('saas_enabled')
    end
    saas_enabled_apps
  end

  def query_installed_native_apps
    Account.current.installed_applications.joins(:application).where('applications.name in (?)', NATIVE_APP_CONFIG.keys).select('applications.name as application_name').collect { |r| r.application_name }
  end

  def get_mktplace_ids_for_installed_native_apps
    installed_apps = query_installed_native_apps
    apps_and_app_ids = Hash[NATIVE_APP_CONFIG.stringify_keys.keys.zip(MarketplaceConfig::SAAS_NATIVE_APPS.values.flatten)]
    installed_app_ids = []
    installed_apps.each { |app|  installed_app_ids << apps_and_app_ids[app] }
    installed_app_ids
  end
  end
end
