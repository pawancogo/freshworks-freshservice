# frozen_string_literal: true

module DynamicUi
  # Privilege checks for LNB widgets, called from LnbConstants privilege_check lambdas.
  module LnbPrivilege
    extend self

    def freddy?(_user, account)
      account.can_show_insights?
    end

    # ---------------------------------------------------------------------------------
    # Dashboard
    # ---------------------------------------------------------------------------------

    def dashboard?(user, _account)
      user.privilege?(:helpdesk_actions)
    end

    def this_helpdesk?(user, _account)
      user.privilege?(:helpdesk_actions)
    end

    def msp_dashboard?(user, account)
      user.privilege?(:helpdesk_actions) && account.multi_account_msp_enabled?
    end

    # ---------------------------------------------------------------------------------
    # Clients
    # ---------------------------------------------------------------------------------

    def clients?(_user, _account)
      WorkspaceStrategies::Helpers::Workspace.fetch('show_client_icon?')
    end

    # ---------------------------------------------------------------------------------
    # Tickets
    # ---------------------------------------------------------------------------------

    def tickets?(user, _account)
      any_workspace_privilege?(user, :manage_tickets)
    end

    def ticket_list?(user, account)
      tickets?(user, account)
    end

    def ticket_kanban?(user, account)
      tickets?(user, account)
    end

    # ---------------------------------------------------------------------------------
    # Employee Journeys
    # ---------------------------------------------------------------------------------

    def onboarding_requests?(user, account)
      account.features_included?(:employee_onboarding) &&
        (any_workspace_privilege?(user, :view_all_onboarding_requests) || user.onboarding_user?)
    end

    def offboarding_requests?(user, account)
      account.features_included?(:offboarding) &&
        (any_workspace_privilege?(user, :view_all_offboarding_requests) || user.offboarding_user?)
    end

    def journey_requests?(user, account)
      account.journeys_enabled? && any_workspace_privilege?(user, :view_journey_requests)
    end

    def journey_activities?(user, account)
      account.journeys_enabled? && account.esm_jnys_activity_list? && any_workspace_privilege?(user, :view_journey_requests)
    end

    def employees?(user, account)
      return false unless account.features_included?(:employee_onboarding)

      onboarding_requests?(user, account) ||
        offboarding_requests?(user, account) ||
        journey_requests?(user, account) ||
        journey_activities?(user, account)
    end

    def journeys?(user, account)
      return false if account.features_included?(:employee_onboarding)

      journey_requests?(user, account) ||
        journey_activities?(user, account) ||
        offboarding_requests?(user, account)
    end

    # ---------------------------------------------------------------------------------
    # Problems
    # ---------------------------------------------------------------------------------

    def problems?(user, account)
      account.features_included?(:itil_modules) && any_workspace_privilege?(user, :view_problems)
    end

    # ---------------------------------------------------------------------------------
    # Changes
    # ---------------------------------------------------------------------------------

    def changes?(user, account)
      account.features_included?(:itil_modules) && any_workspace_privilege?(user, :view_changes)
    end

    # ---------------------------------------------------------------------------------
    # Releases
    # ---------------------------------------------------------------------------------

    def releases?(user, account)
      account.features_included?(:itil_modules) && any_workspace_privilege?(user, :view_releases)
    end

    # ---------------------------------------------------------------------------------
    # Tasks
    # ---------------------------------------------------------------------------------

    def tasks?(user, _account)
      user.agent? && %i[manage_tickets view_problems view_changes view_releases view_projects manage_ticket_tasks].any? do |priv|
        any_workspace_privilege?(user, priv)
      end
    end

    # ---------------------------------------------------------------------------------
    # AI Agents
    # ---------------------------------------------------------------------------------

    def ai_agents?(user, account)
      user.is_account_admin? && account.chat_ai_agent_studio_enabled?
    end

    # ---------------------------------------------------------------------------------
    # Timesheets
    # ---------------------------------------------------------------------------------

    def timesheets?(user, account)
      user.privilege?(:view_time_entries) && account.advanced_time_tracking?
    end

    # ---------------------------------------------------------------------------------
    # IT Operations
    # ---------------------------------------------------------------------------------

    def it_operations?(user, account)
      service_awareness_group_mode?(account, user) || alert_nav_enabled?(account, user)
    end

    def service_list?(user, account)
      service_awareness_group_mode?(account, user)
    end

    def alerts?(user, account)
      alert_nav_enabled?(account, user)
    end

    # ---------------------------------------------------------------------------------
    # D42 Applications
    # ---------------------------------------------------------------------------------

    def applications?(user, account)
      itam_d42_ham_enabled?(user, account) || itam_d42_sam_enabled?(user, account)
    end

    def d42_business_services?(user, account)
      itam_d42_ham_enabled?(user, account)
    end

    def d42_application_groups?(user, account)
      itam_d42_sam_enabled?(user, account)
    end

    def d42_application_component?(user, account)
      itam_d42_sam_enabled?(user, account)
    end

    def d42_certificates?(user, account)
      itam_d42_sam_enabled?(user, account)
    end

    def d42_itam_application_services?(user, account)
      itam_d42_sam_enabled?(user, account)
    end

    # ---------------------------------------------------------------------------------
    # FS Assets
    # ---------------------------------------------------------------------------------

    def assets?(user, account)
      return false if account.itam_powered_from_device42?

      inventory?(user, account) ||
        cloud_assets?(user, account) ||
        software?(user, account) ||
        assets_contracts?(user, account) ||
        assets_purchase_orders?(user, account)
    end

    def inventory?(user, account)
      !account.itam_powered_from_device42? && account.ham_enabled? && any_workspace_privilege?(user, :view_ci)
    end

    def cloud_assets?(user, account)
      !account.itam_powered_from_device42? && account.features_included?(:cmdb) && any_workspace_privilege?(user, :view_ci)
    end

    def software?(user, account)
      !account.itam_powered_from_device42? && account.sam_enabled? && any_workspace_privilege?(user, :view_ci)
    end

    def assets_contracts?(user, account)
      any_workspace_privilege?(user, :view_contracts) && account.features_included?(:contract)
    end

    def assets_purchase_orders?(user, account)
      any_workspace_privilege?(user, :view_purchase_orders) && account.features_included?(:purchase_order)
    end

    # ---------------------------------------------------------------------------------
    # D42 Assets
    # ---------------------------------------------------------------------------------

    def d42_assets?(user, account)
      return false unless account.itam_powered_from_device42?

      d42_inventory?(user, account) ||
        d42_software?(user, account) ||
        assets_contracts?(user, account) ||
        assets_purchase_orders?(user, account)
    end

    def d42_inventory?(user, account)
      itam_d42_ham_enabled?(user, account)
    end

    def d42_software?(user, account)
      itam_d42_sam_enabled?(user, account)
    end

    # ---------------------------------------------------------------------------------
    # Projects
    # ---------------------------------------------------------------------------------

    def projects_legacy?(user, account)
      !user.access_new_gen_pm? && account.features_included?(:project) && any_workspace_privilege?(user, :view_projects)
    end

    # ---------------------------------------------------------------------------------
    # FR Project Management
    # ---------------------------------------------------------------------------------

    def fr_project_management?(user, _account)
      user.access_new_gen_pm?
    end

    def fr_pm_nested?(user, _account)
      user.access_new_gen_pm?
    end

    def workload?(user, account)
      !user.business_agent? && account.workload_management_enabled? && user.manage_own_workload? && user.manage_members_workload?
    end

    # ---------------------------------------------------------------------------------
    # Knowledge Base
    # ---------------------------------------------------------------------------------

    def solutions?(user, account)
      show_kbase_insights_menu?(user, account) || solutions_simple_visible?(user, account)
    end

    def solutions_v1?(user, account)
      !kbase_insights?(user, account) && solutions_simple_visible?(user, account)
    end

    def kbase?(user, account)
      kbase_insights?(user, account) && solutions_simple_visible?(user, account)
    end

    def kbase_insights?(user, account)
      show_kbase_insights_menu?(user, account)
    end

    # ---------------------------------------------------------------------------------
    # Reports
    # ---------------------------------------------------------------------------------

    def report_new_analytics?(user, account)
      any_workspace_privilege?(user, :view_itil_advanced_reports) &&
        (account.access_analytics? || account.features_included?(:freshvisuals))
    end

    def report_fr_projects_analytics?(user, account)
      account.fr_pm_enabled? && any_workspace_privilege?(user, :view_manage_project_task_reports) &&
        (account.access_analytics? || account.features_included?(:freshvisuals))
    end

    def report_standard?(_user, account)
      account.access_default_reports? &&
        (Itil::CustomReport.featured_report_modules.any? || Itil::CustomReport.add_default_ticket_reports?)
    end

    def report_post_incident?(user, account)
      return false unless account.features_included?(:major_incident)

      mi_workspaces = account.major_incident_enabled_workspaces
      return false if mi_workspaces.blank?

      if Workspace.multi_workspace_mode?
        mi_workspaces.any? do |workspace|
          user.helpdesk_agent? && user.privilege?(:manage_tickets, options: { workspace_id: workspace.display_id })
        end
      else
        user.helpdesk_agent? && user.privilege?(:manage_tickets, options: { workspace_id: Workspace.primary_workspace_display_id })
      end
    end

    def report_documents?(user, account)
      account.esm_doc_list_view? &&
        any_workspace_privilege?(user, :manage_tickets) &&
        (any_workspace_privilege?(user, :view_requested_document) ||
          any_workspace_privilege?(user, :view_requested_document_restricted))
    end

    def reports?(user, account)
      report_standard?(user, account) ||
        report_new_analytics?(user, account) ||
        report_fr_projects_analytics?(user, account) ||
        report_post_incident?(user, account) ||
        report_documents?(user, account)
    end

    # ---------------------------------------------------------------------------------
    # Settings
    # ---------------------------------------------------------------------------------

    def settings?(user, _account)
      user.privilege?(:manage_tickets) && user.user_workspaces(:view_admin).blank? && !user.requester_with_pm_access?
    end

    def admin?(user, _account)
      user.user_workspaces(:view_admin).present?
    end

    # ---------------------------------------------------------------------------------
    # Unified Analytics
    # ---------------------------------------------------------------------------------

    def unified_analytics?(user, account)
      account.er_unified_analytics?
    end

    private

    def any_workspace_privilege?(user, privilege)
      user.user_workspaces(privilege).present?
    end

    def portal_allows_solutions?(account)
      account.portal_config?(:open_solutions)
    end

    def solutions_simple_visible?(user, account)
      (user.present? || portal_allows_solutions?(account)) &&
        any_workspace_privilege?(user, :view_solutions)
    end

    def knowledge_insights_enabled?(user, account)
      any_workspace_privilege?(user, :publish_solution) &&
        any_workspace_privilege?(user, :view_manage_knowledge_cues) &&
        account.features_included?(:kbase_insights) &&
        account.features_included?(:kbase_insights_onboard)
    end

    def show_kbase_insights_menu?(user, account)
      if account.kbase_insights_temp_flag_enabled?
        account.kbase_insights_page_visible?
      else
        knowledge_insights_enabled?(user, account)
      end
    end

    def service_awareness_group_mode?(account, user)
      !account.itam_powered_from_device42? &&
        account.features_included?(:service_awareness) &&
        any_workspace_privilege?(user, :view_ci)
    end

    def alert_nav_enabled?(account, user)
      account.features_included?(:alert_management) && any_workspace_privilege?(user, :view_alerts)
    end

    def itam_d42_ham_enabled?(user, account)
      account.features_included?(:hardware_asset_management) &&
        account.itam_powered_from_device42? &&
        any_workspace_privilege?(user, :view_ci)
    end

    def itam_d42_sam_enabled?(user, account)
      account.features_included?(:software_asset_management) &&
        account.itam_powered_from_device42? &&
        any_workspace_privilege?(user, :view_ci)
    end
  end
end
