# frozen_string_literal: true

# Common methods module for portal-related functionality shared between PortalsController and MultiplePortalsController
# rubocop:disable Style/ClassAndModuleChildren
module Portal::PortalsCommonMethods
  private

  def parse_sso_default_params
    return unless current_account.freshid_org_v2_enabled?

    sso_default = portal_params.dig(:preferences, :sso_redirect)
    if sso_default.present?
      apply_sso_selection(sso_default)
    elsif portal&.default_sso&.present?
      portal.preferences.delete('sso_redirect')
    end
  end

  def apply_sso_selection(sso_default)
    target_portal = portal || current_portal
    selected_sso = current_portal.get_sso_config(
      sso_default,
      current_portal.get_module_data(fetch_authconfig_from_org(target_portal))
    )
    sso_default_validate_error(portal) if selected_sso.nil?
    portal_params[:preferences]['sso_redirect'] = selected_sso&.transform_keys(&:to_s)
  end

  def va_controlled_rollout_permitted?
    Account.current.va_controlled_rollout_permitted?
  end

  def account_has_single_portal?
    current_account.present? && current_account.total_portals == 1
  end

  def clear_logo_and_fav_icon
    portal.logo.destroy if delete_logo? && portal.logo.present?
    portal.fav_icon.destroy if delete_fav_icon? && portal.fav_icon.present?
  end

  def delete_logo?
    current_account.mee_multiple_portals_erm? && !attributes.key?(:logo_attributes) && logo_reset?
  end

  def logo_reset?
    ActiveModel::Type::Boolean.new.cast(portal_params[:logo_delete])
  end

  def delete_fav_icon?
    current_account.mee_multiple_portals_erm? && !attributes.key?(:fav_icon_attributes) && fav_icon_reset?
  end

  def fav_icon_reset?
    ActiveModel::Type::Boolean.new.cast(portal_params[:fav_icon_delete])
  end

  def multiple_portals_flag_enabled?
    WorkspaceStrategies::Helpers::Portal.fetch('multiple_portals_flag_enabled', current_account)
  end

  def sso_default_validate_error(portal_obj)
    portal_obj.errors.add(:sso_default, I18n.t('admin.security.invalid_sso'))
    render_custom_errors(portal_obj)
  end

  def portal_params
    params.dig(:product, :portal_attributes) || {}
  end
end
# rubocop:enable Style/ClassAndModuleChildren
