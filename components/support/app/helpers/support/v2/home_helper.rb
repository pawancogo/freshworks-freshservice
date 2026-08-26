# frozen_string_literal: true
module Support::V2::HomeHelper
  def portal_info
    @_portal_info ||= Support::PortalWrapper.new(portal: current_portal, params: params)
  end

  def features_json
    sanitize_json(common_features.merge!(current_user ? logged_in_features : non_logged_in_features))
  end

  def home_data
    sanitize_json(announcement: banner_announcement)
  end

  def banner_announcement
    return {} if announcements_restricted?
    announcement_scoper.limit(1).as_blueprint
  end

  def announcement_scoper
    current_account.itil_announcements.esm_applicable.from_portal_workspaces.active_announcements.visible_to(current_user)
  end

  def announcements_restricted?
    !current_account.features_included?(:forums) || Support::PortalFeatures.portal_restricted_for_non_logged_in?
  end

  def show_delegation_banner?
    current_user && current_account&.features_included?(:delegate_approvals) && Itil::Delegation.current_delegation(current_user.id)
  end

  def journey_access
    @response ||= ::Journeys::ApiHelper.fetch_data(:verify_stakeholder, {})
  end

  def initiate_journey_access?
    return false unless current_user && Account.current.journeys_enabled?
    response = journey_access
    response.present? ? response['result'] : false
  end

  def journey_requests?
    return false unless current_user && Account.current.journeys_enabled?
    response = journey_access
    response.present? ? response['journey_request_exists'].presence || false : false
  end

  private

  def non_logged_in_features
    {
      signup: portal_info.includes_feature?(:signup_link),
      freshid: portal_info.includes_feature?(:fresh_id),
      fresh_id_v2: portal_info.includes_feature?(:fresh_id_v2),
      incident_enabled: portal_info.includes_feature?(:anonymous_tickets),
      solutions_enabled: portal_info.includes_feature?(:open_solutions),
      captcha: portal_info.includes_feature?(:captcha),
      esm_enhancements_enabled: true,
      msp_enabled: Account.current.msp_enabled?
    }
  end

  def logged_in_features
    {
      cmdb_enabled: Account.current.ham_enabled? && portal_info.includes_feature?(:ticket_attach_asset),
      onboarding: portal_info.includes_feature?(:employee_onboarding),
      offboarding: portal_info.includes_feature?(:offboarding),
      journeys: Account.current.journeys_enabled?,
      service_catalog: portal_info.includes_feature?(:service_catalog),
      requester_search: portal_info.includes_feature?(:portal_requester_search) && !current_account.msp_enabled?,
      fresh_id_v2: portal_info.includes_feature?(:fresh_id_v2),
      ticket_search_asset: portal_info.includes_feature?(:ticket_search_asset),
      delegate_approvals: portal_info.includes_feature?(:delegate_approvals),
      change: portal_info.includes_feature?(:request_for_change),
      project_management: current_user.requester_with_pm_access?,
      service_request_description: current_account.service_request_description?,
      esm_enhancements_enabled: true,
      parallel_approvals: Account.current.parallel_approvals?,
      msp_enabled: Account.current.msp_enabled?,
      ticket_archival_enabled: Account.current.ticket_archival?,
      journeys_enabled: portal_info.includes_feature?(:journeys),
      itam_powered_from_device42: Account.current.itam_powered_from_device42?,
      freddy_agent_enabled: current_portal.va_enabled? && current_user.active? && !Account.current.msp_enabled?,
      dew_freddy_icon_enabled: dew_freddy_icon_enabled?,
      post_incident_reports_enabled: portal_info.includes_feature?(:major_incident)
    }
  end

  def common_features
    {
      freshid: portal_info.includes_feature?(:fresh_id),
      auto_suggest_solutions: portal_info.includes_feature?(:auto_suggest_solutions),
      business_rules: portal_info.includes_feature?(:business_rules),
      department_search: portal_info.includes_feature?(:department_search),
      google_sso: portal_info.includes_feature?(:google_signin),
      solution_folder_hierarchy: Account.current.solution_folder_hierarchy_allowed?
    }
 end
end
