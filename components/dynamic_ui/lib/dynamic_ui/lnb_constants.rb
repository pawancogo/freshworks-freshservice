# frozen_string_literal: true

module DynamicUi
  # LNB tree: structure + privilege_check wired to LnbPrivilege helpers.
  module LnbConstants
    WIDGET_PERSIST_KEYS = %w[identifier pinned].freeze

    # Top-level widget keys:
    # - position: 0-based index into the merged array (saved rows + appended non-forced gaps), used only
    #   when force_position is true for a widget that is not yet in saved prefs.
    # - force_position: when true, a gap widget is inserted at `position` and shifts other rows down;
    #   ignored if the identifier is already present in saved preferences.
    LNB = {
      widgets: [
        { identifier: 'ai_insights_reporting', locked: true,
          privilege_check: ->(u, a) { LnbPrivilege.unified_analytics?(u, a) && LnbPrivilege.freddy?(u, a) && LnbPrivilege.reports?(u, a) },
          children: [
            { identifier: 'ai_insights_analytics',
              privilege_check: ->(u, a) { LnbPrivilege.report_new_analytics?(u, a) } },
            { identifier: 'fr_projects_analytics',
              privilege_check: ->(u, a) { LnbPrivilege.report_fr_projects_analytics?(u, a) } },
            { identifier: 'standard_reports',
              privilege_check: ->(u, a) { LnbPrivilege.report_standard?(u, a) } },
            { identifier: 'post_incident_report',
              privilege_check: ->(u, a) { LnbPrivilege.report_post_incident?(u, a) } },
            { identifier: 'documents',
              privilege_check: ->(u, a) { LnbPrivilege.report_documents?(u, a) } }
          ] },

        { identifier: 'freddy', locked: true,
          privilege_check: ->(u, a) { LnbPrivilege.freddy?(u, a) && !LnbPrivilege.unified_analytics?(u, a) } },

        { identifier: 'dashboard', locked: true,
          privilege_check: ->(u, a) { LnbPrivilege.dashboard?(u, a) },
          children: [
            { identifier: 'this_helpdesk',
              privilege_check: ->(u, a) { LnbPrivilege.this_helpdesk?(u, a) } },
            { identifier: 'msp_dashboard',
              privilege_check: ->(u, a) { LnbPrivilege.msp_dashboard?(u, a) } }
          ] },

        { identifier: 'clients', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.clients?(u, a) } },
        # Example of a new widget that should be inserted at position 3 in the merged list
        # { identifier: 'new_module_name', locked: false, force_position: true, position: 3,
        #  privilege_check: ->(u, a) { LnbPrivilege.new_module_name?(u, a) } },
        { identifier: 'tickets', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.tickets?(u, a) },
          children: [
            { identifier: 'ticket_list',
              privilege_check: ->(u, a) { LnbPrivilege.ticket_list?(u, a) } },
            { identifier: 'ticket_kanban',
              privilege_check: ->(u, a) { LnbPrivilege.ticket_kanban?(u, a) } }
          ] },

        { identifier: 'employees', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.employees?(u, a) },
          children: [
            { identifier: 'onboarding_requests',
              privilege_check: ->(u, a) { LnbPrivilege.onboarding_requests?(u, a) } },
            { identifier: 'offboarding_requests',
              privilege_check: ->(u, a) { LnbPrivilege.offboarding_requests?(u, a) } },
            { identifier: 'journey_requests',
              privilege_check: ->(u, a) { LnbPrivilege.journey_requests?(u, a) } },
            { identifier: 'journey_activities',
              privilege_check: ->(u, a) { LnbPrivilege.journey_activities?(u, a) } }
          ] },

        { identifier: 'journeys', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.journeys?(u, a) },
          children: [
            { identifier: 'journey_requests',
              privilege_check: ->(u, a) { LnbPrivilege.journey_requests?(u, a) } },
            { identifier: 'journey_activities',
              privilege_check: ->(u, a) { LnbPrivilege.journey_activities?(u, a) } },
            { identifier: 'offboarding_requests',
              privilege_check: ->(u, a) { LnbPrivilege.offboarding_requests?(u, a) } }
          ] },

        { identifier: 'problems', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.problems?(u, a) } },

        { identifier: 'changes', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.changes?(u, a) } },

        { identifier: 'releases', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.releases?(u, a) } },

        { identifier: 'tasks', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.tasks?(u, a) } },

        { identifier: 'timesheets', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.timesheets?(u, a) } },

        { identifier: 'it_operations', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.it_operations?(u, a) },
          children: [
            { identifier: 'service_list',
              privilege_check: ->(u, a) { LnbPrivilege.service_list?(u, a) } },
            { identifier: 'alerts',
              privilege_check: ->(u, a) { LnbPrivilege.alerts?(u, a) } }
          ] },

        { identifier: 'd42_applications', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.applications?(u, a) },
          children: [
            { identifier: 'business_services',
              privilege_check: ->(u, a) { LnbPrivilege.d42_business_services?(u, a) } },
            { identifier: 'application_groups',
              privilege_check: ->(u, a) { LnbPrivilege.d42_application_groups?(u, a) } },
            { identifier: 'application_component',
              privilege_check: ->(u, a) { LnbPrivilege.d42_application_component?(u, a) } },
            { identifier: 'certificates',
              privilege_check: ->(u, a) { LnbPrivilege.d42_certificates?(u, a) } },
            { identifier: 'itam_application_services',
              privilege_check: ->(u, a) { LnbPrivilege.d42_itam_application_services?(u, a) } }
          ] },

        { identifier: 'assets', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.assets?(u, a) },
          children: [
            { identifier: 'inventory',
              privilege_check: ->(u, a) { LnbPrivilege.inventory?(u, a) } },
            { identifier: 'cloud_assets',
              privilege_check: ->(u, a) { LnbPrivilege.cloud_assets?(u, a) } },
            { identifier: 'software',
              privilege_check: ->(u, a) { LnbPrivilege.software?(u, a) } },
            { identifier: 'contracts',
              privilege_check: ->(u, a) { LnbPrivilege.assets_contracts?(u, a) } },
            { identifier: 'purchase_orders',
              privilege_check: ->(u, a) { LnbPrivilege.assets_purchase_orders?(u, a) } }
          ] },

        { identifier: 'd42_assets', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.d42_assets?(u, a) },
          children: [
            { identifier: 'd42_inventory',
              privilege_check: ->(u, a) { LnbPrivilege.d42_inventory?(u, a) } },
            { identifier: 'd42_software',
              privilege_check: ->(u, a) { LnbPrivilege.d42_software?(u, a) } },
            { identifier: 'contracts',
              privilege_check: ->(u, a) { LnbPrivilege.assets_contracts?(u, a) } },
            { identifier: 'purchase_orders',
              privilege_check: ->(u, a) { LnbPrivilege.assets_purchase_orders?(u, a) } }
          ] },

        { identifier: 'ai_agents', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.ai_agents?(u, a) } },

        { identifier: 'projects', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.projects_legacy?(u, a) } },

        { identifier: 'fr_project_management', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.fr_project_management?(u, a) },
          children: [
            { identifier: 'fr_projects',
              privilege_check: ->(u, a) { LnbPrivilege.fr_pm_nested?(u, a) } },
            { identifier: 'fr_projects_tasks',
              privilege_check: ->(u, a) { LnbPrivilege.fr_pm_nested?(u, a) } },
            { identifier: 'fr_projects_templates',
              privilege_check: ->(u, a) { LnbPrivilege.fr_pm_nested?(u, a) } }
          ] },

        { identifier: 'workload', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.workload?(u, a) } },

        { identifier: 'solutions', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.solutions?(u, a) },
          children: [
            { identifier: 'solutions_v1',
              privilege_check: ->(u, a) { LnbPrivilege.solutions_v1?(u, a) } },
            { identifier: 'kbase',
              privilege_check: ->(u, a) { LnbPrivilege.kbase?(u, a) } },
            { identifier: 'kbase_insights',
              privilege_check: ->(u, a) { LnbPrivilege.kbase_insights?(u, a) } }
          ] },

        { identifier: 'reports', locked: false, force_position: true, position: 1,
          privilege_check: ->(u, a) { LnbPrivilege.reports?(u, a) && !(LnbPrivilege.unified_analytics?(u, a) && LnbPrivilege.freddy?(u, a)) },
          children: [
            { identifier: 'new_analytics',
              privilege_check: ->(u, a) { LnbPrivilege.report_new_analytics?(u, a) } },
            { identifier: 'fr_projects_analytics',
              privilege_check: ->(u, a) { LnbPrivilege.report_fr_projects_analytics?(u, a) } },
            { identifier: 'standard_reports',
              privilege_check: ->(u, a) { LnbPrivilege.report_standard?(u, a) } },
            { identifier: 'post_incident_report',
              privilege_check: ->(u, a) { LnbPrivilege.report_post_incident?(u, a) } },
            { identifier: 'documents',
              privilege_check: ->(u, a) { LnbPrivilege.report_documents?(u, a) } }
          ] },

        { identifier: 'settings', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.settings?(u, a) } },

        { identifier: 'admin', locked: false,
          privilege_check: ->(u, a) { LnbPrivilege.admin?(u, a) } }
      ]
    }.freeze

    LNB_LOOKUP = LNB[:widgets].index_by { |w| w[:identifier] }.freeze
    LNB_IDS = LNB[:widgets].map { |w| w[:identifier] }.freeze
    LNB_CHILD_LOOKUPS = LNB[:widgets].each_with_object({}) do |w, h|
      h[w[:identifier]] = (w[:children] || []).index_by { |c| c[:identifier] }.freeze
    end.freeze
    LNB_VALID_IDS = LNB[:widgets].flat_map do |w|
      [w[:identifier]] + (w[:children] || []).map { |c| c[:identifier] }
    end.to_set.freeze
    PREFERENCES_PERMITTABLE_KEYS = [:widgets].freeze
  end
end
