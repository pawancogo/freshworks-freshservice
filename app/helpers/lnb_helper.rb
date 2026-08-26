# frozen_string_literal: true

module LnbHelper
  def bootstrap_lnb_preferences
    @_bootstrap_lnb_preferences ||= compute_lnb_preferences
  end

  def compute_lnb_preferences
    return nil if current_user.blank? || current_account.blank?
    # Flag check can be removed after GA.
    return nil unless current_account.emb_lnb_customisation?

    mt = 'lnb'
    config = DynamicUi::WidgetConfig::MODULE_MAP[mt]
    raw_prefs = current_user.agent&.module_preferences_from_cache || {}
    saved_prefs = raw_prefs[mt]

    widgets = DynamicUi::MergeService.new(
      config: config,
      saved_prefs: saved_prefs,
      user: current_user,
      account: current_account,
      module_type: mt
    ).call

    { widgets: widgets }
  end
end
