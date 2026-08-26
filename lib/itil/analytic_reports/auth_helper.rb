module Itil::AnalyticReports::AuthHelper

  include Portal::PortalUrl
  include Helpdesk::Utils::LocaleMethods
  include Itil::AnalyticReports::Constants

  # Asset-related modules that inherit permissions from Assets module when Device42 is enabled
  ITAM_ASSET_MODULES = ['Devices', 'Operating Systems', 'Software', 'Resources', 'Tags'].freeze

  def user_authorization_token(user)
    JWT.encode(token_payload(user), WorkspaceStrategies::Helpers::Analytics.fetch('client_secret'), 'HS256')
  end

  def token_payload(user)
    epoch_now = Time.now.to_i
    payload = {
      'firstName' => user.first_name,
      'lastName' =>  user.last_name,
      'email' => user.email,
      'timezone' => ActiveSupport::TimeZone::MAPPING[user.time_zone],
      'tenantId' => user.account_id,
      'userId' => user.id,
      'sessionExpiration' => epoch_now + 10.hours, #CG session expiration
      'portalUrl' => fetch_portal_full_url(WorkspaceStrategies::Helpers::Portal.fetch('default_portal')),
      'iat' => epoch_now, #issued at
      'exp' => epoch_now + 1.minutes, #token expires at
      'mode' => Account.current.msp_enabled? ? 'msp' : 'sd',
      'timeFormat' => user.time_format.to_i
    }
    payload['exportUrl'] = Account.current.full_domain_url unless BaseRedis.key_exists?(Redis::RedisKeys::ANALYTICS_SKIP_EXPORT_URL)
    user_locale = user.language
    payload['language'] = RAILS_ISO_LOCALE_MAPPINGS_ANALYTICS[user_locale] || user_locale
    # 'roles' should be sent as JSON string
    # if the account has report privileges (nested roles under view analytics) enabled then use that privilege to construct the auth payload
    # else if give full permission to the user
    if Account.current.view_roles_page?
      payload['roles'] = construct_roles_payload(user).to_json
      payload['pii_mode'] = pii_visible?(user) ? 'visible' : 'hidden'
    else
      payload['roles'] = "{\"global\":\"Manage\",\"module\":{\"Software\":\"Manage\",\"Purchase Orders\":\"Manage\",\"Contracts\":\"Manage\",\"Virtual Agent\":\"Manage\",\"Orchestration Transactions\":\"Manage\",\"Alerts\":\"Manage\",\"On-call Schedules\":\"Manage\",\"On-call Notifications\":\"Manage\",\"Timesheet\":\"Manage\",\"Departments\":\"Manage\",\"Groups\":\"Manage\",\"Users\":\"Manage\",\"Tasks\":\"Manage\",\"Assets\":\"Manage\",\"Releases\":\"Manage\",\"Changes\":\"Manage\",\"Problems\":\"Manage\",\"Tickets\":\"Manage\",\"Solutions\":\"Manage\",\"Onboarding Requests\":\"Manage\",\"Offboarding Requests\":\"Manage\",\"Freddy Copilot Usage\":\"Manage\",\"Survey Question\":\"Manage\", \"Survey Responses\":\"Manage\",\"Freddy AI Agent\":\"Manage\",\"Timeoff Requests\":\"Manage\"}}"
      roles_hash = JSON.load(payload['roles'])
      roles_hash['module']['Survey Question'] = 'Manage' unless Account.current.csat_survey_serv?
      module_privileges['Survey Responses'] = module_privileges['Survey Question']
      roles_hash['module']['Solutions'] = 'Manage'
      if Account.current.features_included?(:service_awareness) && Account.current.show_shm_reports?
        roles_hash['module']['Services'] = 'Manage'
      else
        roles_hash['module']['Services'] = 'None'
      end
      roles_hash['module']['Freddy Copilot Usage'] = 'Manage'
      roles_hash['module']['Freddy Copilot Feedback'] = roles_hash['module']['Freddy Copilot Usage']
      payload['roles'] = roles_hash.to_json
    end
    payload
  end

  # order of this constant shouldn't be modified.
  # construct_roles_payload refers report_modules and report_privileges.yml to construct user privileges. Hence this order needs to be maintained.
  def report_modules
    WorkspaceStrategies::Helpers::Analytics.fetch('report_modules')
  end

  def analytics_auth_token
    JWT.encode({
                 tenantId: Account.current.id,
               }, WorkspaceStrategies::Helpers::Analytics.fetch('client_secret'), 'HS256')
  end

  private

  def construct_roles_payload(user)
    privilege_sum = user.roles.pluck(:report_privileges).map { |p| p.to_i }.reduce(:|)
    # when IT agent has access only to business workspace(s), restricting PCR, oncall reports permissions.
    privilege_sum = business_workspace_accessible_reports(privilege_sum) if !user.business_agent? && (user.workspaces.visible&.map(&:display_id) & Workspace.non_business_ws_ids).empty?
    privilege_sum = business_workspace_accessible_reports_it(privilege_sum) if it_workpaces_report_privileges(user)
    privilege_sum = business_agent_accessible_reports(privilege_sum) if user.business_agent? || Account.current.esm_cloud_type?
    privileges = privilege_sum.to_s(2).rjust(report_modules.size * 3, '0').scan(/.{3}/).map { |p| p.to_i(2) }
    module_privileges = report_modules.zip(privileges).map { |val, privilege| [val, PRIVILEGE_VALUE_MAP[privilege]] }
    module_privileges = Hash[module_privileges]

    # specific handle to resuse the oncall-schedule privilege to on-call notifications
    module_privileges['On-call Notifications'] = module_privileges['On-call Schedules']

    module_privileges['Survey Question'] = module_privileges['Tickets'] unless Account.current.csat_survey_serv?
    module_privileges['Survey Responses'] = module_privileges['Survey Question']

    # Asset-related modules inherit permissions from Assets module only when Device42 is enabled
    if Account.current.itam_powered_from_device42?
      ITAM_ASSET_MODULES.each do |module_name|
        module_privileges[module_name] = module_privileges['Assets']
      end
    end
    module_privileges['eSignature Usage'] = user.privilege?(:manage_account) ? 'Manage' : 'None'

    module_privileges['custom_module'] = 'None' unless user.privilege?(:manage_dispatch_rules)
    module_privileges['Journey Request Activities'] = module_privileges['Journey Requests']
    module_privileges['Freddy Copilot Feedback'] = module_privileges['Freddy Copilot Usage']
    result_hash = {
       global: PRIVILEGE_VALUE_MAP[privileges.max],
       module: module_privileges,
       hasAdminAccess: user&.is_account_admin?
     }
    result_hash[:curatedRestrictions] = user_curated_restrictions(user)
    result_hash[:insightsFeatureConfig] = insights_settings_config(user) if Account.current&.mee_insights_settings?
    result_hash
  end

  def business_agent_accessible_reports(privilege_sum)
    privilege_sum & Role.reports_mask(BUSINESS_AGENT_ALLOWED_REPORT_PRIVILEGES)
  end

  def ws_ids_of_privilege_list(user)
    user.user_workspaces_for_report_privileges
  end

  def check_report_access_in_business_workspace(user)
    (ws_ids_of_privilege_list(user) & Workspace.business_ws_ids).empty?
  end

  def ba_it_workspace_check(user)
    # check whether agent is in IT workspace or not
    !(user.workspaces.visible&.map(&:display_id) & Workspace.non_business_ws_ids).empty?
  end

  def ba_non_it_workspace_check(user)
    # check whether agent is in business workspace or not
    (user.workspaces.visible&.map(&:display_id) & Workspace.business_ws_ids).empty?
  end
  def it_workpaces_report_privileges(user)
    user.business_agent? && ba_it_workspace_check(user) && (ba_non_it_workspace_check(user) || check_report_access_in_business_workspace(user))
  end
  def business_workspace_accessible_reports(privilege_sum)
    privilege_sum & Role.reports_mask(BUSINESS_WORKSPACE_ALLOWED_REPORT_PRIVILEGES)
  end

  def business_workspace_accessible_reports_it(privilege_sum)
    privilege_sum & Role.reports_mask(BUSINESS_WORKSPACE_ALLOWED_REPORT_PRIVILEGES_IT)
  end
  def pii_visible?(user)
    user.privilege?(:view_agents) || user.privilege?(:view_contacts)
  end

  def user_curated_restrictions(user)
    user_report_abilities = user.roles.map { |role| role.report_abilities }.flatten
    curated_reports = Account.current.curated_reports_v2? ? curated_reports_mapping_v2.deep_dup : (CURATED_REPORTS_MAPPING_V1 + curated_reports_mapping_v2).map(&:deep_dup)
    if Account.current.csat_survey_serv?
      curated_reports = curated_reports.map do |cr|
        cr[:user_level_privileges] = [:analytics_view_survey_responses] if cr[:report_name] == 'Employee Satisfaction'
        cr
      end
    end
    curated_reports = curated_reports.reject { |curated_report| report_privilege?(user_report_abilities, curated_report) }.map { |curated_report| curated_report[:report_name] }
    curated_reports = filter_cloud_overview_report(curated_reports)
    curated_reports.uniq!
    curated_reports
  end

  def report_privilege?(user_report_abilities, curated_report)
    return true if curated_report[:user_level_privileges].blank?
    curated_report[:user_level_privileges].any? { |privilege| user_report_abilities.include? privilege.to_sym }
  end

  def filter_cloud_overview_report(curated_reports)
    Account.current.itam_hide_assets_report? ? curated_reports << 'Overview of Cloud Assets' : curated_reports
  end

  def insights_settings_config(user)
    executive_insights_user_roles = executive_insights_user_roles_for(user)
    result = { 'Insights': resolve_insights_level(user, executive_insights_user_roles) }
    result['CXOWorkspaces'] = executive_insights_user_roles.map(&:workspace_id).uniq if executive_insights_user_roles.any?
    result
  end

  def executive_insights_user_roles_for(user)
    user&.user_roles&.includes(:role)&.select { |ur| ur.role.name == Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME } || []
  end

  def resolve_insights_level(user, executive_insights_user_roles)
    return 'CXO' if executive_insights_user_roles.any?
    return 'Manage' if user&.ai_freddy_insights_privilege? && user&.analytics_manage_tickets_privilege?
    return 'View' if user&.ai_freddy_insights_privilege?
    'None'
  end
end
