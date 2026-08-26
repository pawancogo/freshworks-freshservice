# frozen_string_literal: true
module Trial
  module Constants
    ADDONS_SUPPORTED_PARAMS = %i(id quantity).freeze
    TRIAL_STATUSES = { active: 1, expired: 2, cancelled: 3 }.freeze
    ENTITY_TYPE = { trial_plan: 1, trial_addon: 2 }.freeze
    BANNER_PARAMS = {
      pre_active: { key: "_addon.", css: "open", type: "info activation_", close: true},
      active: { key: "_addon.trial_cancel_banner", css: "trial-cancel", type: "info ba_trial_addon_active_", close: false},
      to_be_expired: { key: "_addon.trial_expiry_reminder1", css: 'trial-cancel', type: "warning tobe_expired_", close: false},
      expired: { key: "_addon.trial_expiry_reminder2", css: 'trial-cancel', type: "warning expired_", close: true}
    }
    TRIAL_PERIOD_LENGTH = 14
    ADDONS_ID_QUANTITY_MAPPING = { 'business_agents' => 10 }.freeze
    TRIAL_EXPIRY_REMINDER_LENGTH = 9
    EXPIRY_WARNING_LENGTH = 5
    SUBSCRIPTION_FEATURES = %w( business_agent_addon_trial ).freeze
    REMOVE_FEATURE_API_URL = '/subscription-trial/remove-feature'.freeze
    DISMISS_BANNER_API_URL = '/subscription-trial/dismiss-banner'.freeze
    CONTACT_SUPPORT_ENDPOINT = '/subscription-trial/contact-support'.freeze
    BUSINESS_AGENT = :business_agents.freeze
    BUSINESS_ADDON_BANNER = { global: 'global_banner', business: 'workspace_banner'}.freeze
    SUBSCRIPTION_BANNER = %w(business_agents).freeze
  end
end
