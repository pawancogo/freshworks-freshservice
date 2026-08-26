# frozen_string_literal: true
module DewHelper
  DEW_ASSETS_VERSION = {
    'dew-styles' => '0.7.3',
    'dew-theme-generator' => '0.0.8',
    'fs-ui-common' => '0.0.15'
  }.freeze

  # Generates CDN URL for dew assets with proper error handling and caching
  # @param asset_type [String] The type of asset to generate URL for (e.g. 'dew-styles', 'fs-ui-common', 'dew-theme-generator')
  # @return [String] The CDN URL for the asset
  # @example
  #   dew_assets_path('dew-styles') # => "https://assets18.{freshgenie|freshservice}.com/dew-assets/dew-styles/v0.7.3/*"
  #   dew_assets_path('fs-ui-common') # => "https://assets18.{freshgenie|freshservice}.com/dew-assets/fs-ui-common/v0.0.15/*"
  #   dew_assets_path('dew-theme-generator') # => "https://assets18.{freshgenie|freshservice}.com/dew-assets/dew-theme-generator/v0.0.8/*"
  def dew_assets_path(asset_type)
    build_asset_url(asset_type)
  end

  def classic_ui_enabled?
    return false if dew_theme_rolled_out?
    return true if !Account.current.emb_modern_ui_switcher?
    return true if !User.current # todo: consult with BE on this check
    if defined?(params) && params[:preview].present?
      case params[:preview].to_s
      when 'dew'
        return false
      when 'classic'
        return true
      end
    end
    return User.current && User.current.agent? && Account.current.main_portal.preferences.fetch('classic_ui_enabled', true)
  end

  # Check if accessible-color mode is enabled (when apply_dew_color checkbox is checked)
  # Returns true if a theme is selected or holiday theme is enabled
  def apply_accessible_contrast?
    # If a theme is selected or holiday theme is enabled, theme CSS should take precedence
    return true if Account.current.holiday_theme? && User.current&.agent&.holiday_theme_enabled?

    Account.current.main_portal.preferences.fetch('apply_dew_color', true)
  end

  # Get a portal preference value directly from a Portal object (returns actual type, not converted to string)
  # This is a generic method that can fetch any preference value without string conversion
  # @param preference_key [String, Symbol] The preference key to fetch
  # @param portal_object [Portal, nil] Portal object to get preference from, defaults to current main portal
  # @param default_value [Object] Default value if preference key doesn't exist
  # @return [Object] The preference value in its original type (boolean, string, etc.)
  # @example
  #   portal_preference_value('apply_dew_color', pref_obj, true) # => true or false (boolean)
  #   portal_preference_value(:modern_tab_color, pref_obj, '#000000') # => '#D97707' (string)
  def portal_preference_value(key, portal_object, default_value = '')
    portal_object.preferences.fetch(key, default_value)
  end

  def dew_migration_banner_enabled?
    current_account.emb_modern_ui_switcher? && classic_ui_enabled? && account_in_itsm_mode? && !dew_banner_restricted_for_agents?
  end

  def dew_migration_info_dismissed?
    # During the last 7 days before retirement, always show the banner for ITSM accounts.
    return false if account_in_itsm_mode? && classic_theme_retirement_warning_phase?

    # Otherwise, check if user has dismissed the banner
    User.current.agent.dew_migration_banner_dismissed?
  end

  def dew_migration_modal_enabled_msp?
    User.current && User.current.privilege?(:admin_tasks) && Account.current.mee_multiple_portals_erm? && default_dew_theme_for_msp?
  end

  def classic_theme_retirement_warning_phase?
    year, month, date = get_dew_theme_rollout_date
    retirement_date = Date.new(year, month, date) - 7.days

    Date.current > retirement_date
  end

  def dew_force_rollout_date
    year, month, date = get_dew_theme_rollout_date
    Time.zone.local(year, month, date).strftime(current_account.date_type(:short_day_separated))
  end

  def account_after_dew_soft_launch?
    ::NewFeature.greater_than?(:emb_modern_ui_switcher, Account.current.id)
  end

  def dew_enabled_by_default?
    ::BaseRedis.get_key(::Redis::RedisKeys::DEW_THEME_ENABLED_BY_DEFAULT).to_s.to_bool && !dew_migration_excluded?(Account.current.id)
  end

  def default_dew_theme_for_msp?
    account_in_msp_mode? && ::BaseRedis.get_key(::Redis::RedisKeys::DEFAULT_DEW_THEME_FOR_MSP).to_s.to_bool
  end

  def dew_theme_rolled_out?
    (dew_enabled_by_default? || account_after_dew_soft_launch? || default_dew_theme_for_msp?) && User.current && User.current.agent?
  end

  def get_dew_theme_rollout_date
    (::BaseRedis.get_key(::Redis::RedisKeys::DEW_THEME_FORCE_ROLLOUT_DATE) || '2026, 01, 30').split(',').map(&:to_i)
  end

  def dew_freddy_icon_enabled?
    value = current_account.emb_modern_ui_switcher? || ::BaseRedis.get_key(::Redis::RedisKeys::DEW_FREDDY_ICON) || false
    value.to_s.to_bool
  end

  # Do not show the banner for users based on the keys present in DEW_BANNER_DISABLED_ACCOUNTS
  def dew_banner_restricted_for_agents?
    return true unless User.current

    # should hide banner for all the users across all accounts
    whole_accounts_identifier = "disable_dew_banner_for_all"
    return true if check_banner_restriction(whole_accounts_identifier)

    # should hide banner for all the non admin agents across all accounts
    whole_non_admin_identifier = "disable_dew_banner_for_all_non_admins"
    return true if check_banner_restriction(whole_non_admin_identifier) && !User.current.privilege?(:admin_tasks)

    # should not show banner for agents(admins & non admins) in accounts based on the key presence.
    account_level_identifier = Account.current.id
    return true if check_banner_restriction(account_level_identifier)

    # For admins we have to show banner in case both the global keys are not present
    return false if User.current.privilege?(:admin_tasks)
  end

  private

  def build_asset_url(asset_type)
    base_url = common_asset_url_prefix
    version = ::DewHelper::DEW_ASSETS_VERSION[asset_type]

    "#{base_url}/#{asset_type}/v#{version}"   # `v` prefix added to version numbers in the path
  end

  def common_asset_url_prefix
    base_url = $common_asset_host_url_https.sample
    "#{base_url}/dew-assets" if base_url
  end

  def account_in_itsm_mode?
    WorkspaceStrategies::Helpers::AccountSubscription.fetch('default_cloud_type').eql?(:itsm)
  end

  # should we include ESM Mode as well in new product lineup?
  def account_in_msp_mode?
    WorkspaceStrategies::Helpers::AccountSubscription.fetch('default_cloud_type').eql?(:msp)
  end

  def check_banner_restriction(identifier_key)
    BaseRedis.sismember?(Redis::RedisKeys::DEW_BANNER_DISABLED_ACCOUNTS, identifier_key)
  end

  def dew_migration_excluded?(identifier_key)
    BaseRedis.sismember?(Redis::RedisKeys::DEW_MIGRATION_EXCLUDED_ACCOUNTS, identifier_key)
  end
end
