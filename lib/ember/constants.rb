# frozen_string_literal: true

module Ember
  module Constants
    include Ember::PathConstants

    URL_MAPPER = {
      '/a/tickets/board' => :board,
      '/a/tickets' => :tickets,     # Do not change the order between board and tickets !!!
      '/a/solutions' => :solutions,
      '/a/solutions/articles/filters/all_articles' => :kbase,
      '/a/knowledge-insights' => :kbase_insights,
      '/a/applications' => :software,
      '/a/services' => :services,
      '/a/cloud-assets' => :cloud_assets,
      '/a/alerts' => :alerts,
      '/a/purchase_orders' => :purchase_orders,
      '/a/tasks' => :tasks,
      '/a/admin' => :admin,
      '/a/project_management/projects/templates' => :fr_projects_templates,
      '/a/project_management/tasks' => :fr_projects_tasks,
      '/a/project_management/projects' => :fr_projects,
      DASHBOARD_PATH => :dashboard,
      QUEST_PATH => :dashboard,
      LEADERBOARD_PATH => :dashboard,
      'a/admin/marketplace/gallery' => :gallery,
      '/a/workload' => :workload,
      '/a/calendar/work' => :work_calendar,
      '/a/problems' => :problems,
      '/a/changes' => :changes,
      '/a/releases' => :releases,
      '/a/freddy' => :freddy,
      '/a/recommended' => :recommended,
      '/a/employees/onboarding-requests' => :onboarding_requests,
      '/a/employees/offboarding-requests' => :offboarding_requests,
      '/a/post-incident-reports' => :post_incident_report,
      '/a/clients' => :clients,
      '/a/journeys/requests' => :journey_requests,
      '/a/journeys/activities' => :journey_activities,
    }.deep_freeze

    # reverse mapping to get url from module name
    MODULE_URL_MAP = URL_MAPPER.invert.freeze

    ALLOWED_REQUERSTER_PM_URLS = ['/a/project_management', MODULE_URL_MAP[:workload], MODULE_URL_MAP[:work_calendar]]

    EMBER_SUPPORTED_MODULES = %w(tickets changes).deep_freeze

    PM_ENTITY_BASE_URL = '/a/project_management/ws/'.freeze

    # Parent route name should be declare with index('_routNmae_.index').
    # Refer: router transitionTo method https://api.emberjs.com/ember/release/classes/Route/methods/transitionTo?anchor=transitionTo
    ROUTES = {
      recommended: {name: 'recommended.index'},
      tickets: {name: 'tickets.view.index'},
      ticket_show: {name: 'tickets.show.index'},
      board: {name: 'tickets.board.index'},
      freddy: {name: 'freddy'},
      problems: {name: 'problems.view.index'},
      changes: {name: 'changes.view.index'},
      releases: {name: 'releases.view.index'},
      software: {name: 'sam.index'},
      kbase: {name: 'solutions.index.all_articles', models: 'all_articles', options: {queryParams: {page: 1}}},
      kbase_insights: { name: 'knowledge-insights.index' },
      solutions: {name: 'solutions.index.all_articles', models: 'all_articles', options: {queryParams: {page: 1}}},
      cloud_assets: {name: 'cloud-assets.view.index'},
      services: {name: 'services.view.index'},
      alerts: {name: 'alerts.index'},
      tasks: {name: 'tasks.view.index'},
      purchase_orders: {name: 'purchase_orders.index'},
      gallery: {name: 'admin.marketplace.apps.index'},
      business_object: {name: 'admin.business_objects.index'},
      alert_rules: {name: 'admin.itom.alert-rules.index'},
      fr_projects: {name: 'projects.boot', models: 'projects'},
      fr_projects_tasks: {name: 'projects.boot', models: 'tasks'},
      fr_projects_templates: {name: 'projects.boot', models: 'projects/templates'},
      alert_management: {name: 'admin.itom.alert-management.index'},
      response_suggestions: {name: 'admin.response_suggestions'},
      "project-fields": {name: 'admin.project-management.index', models: 'admin-settings/project-form'},
      "project-integrations": {name: 'admin.project-management.index', models: 'admin-settings/integrations'},
      "import-from-jira": {name: 'admin.project-management.index', models: 'admin-settings/jira-import'},
      dashboard: {name: 'dashboard.index'},
      workload: { name: 'workload.index'},
      work_calendar: { name: 'calendar.index'},
      onboarding_requests: { name: 'employees.onboarding.view.index' },
      offboarding_requests: { name: 'employees.offboarding.view.index' },
      post_incident_report: { name: 'post-incident-reports'},
      clients: { name: 'clients.view.index'},
      journey_requests: { name: 'journeys.requests.view.index' },
      journey_activities: { name: 'journeys.activities.view.index' },
    }

    URL_PATH_CHECKER_FOR_FULL_PAGE = [
      %r{/a/schedule-maintenance/?$},
      %r{/a/change-legacy/?$},
      %r{/a/assets/[0-9]+/relationship-map/?$},
      %r{/a/applications/[0-9]+/relationship-map/?$},
      %r{/a/services/[0-9]+/relationship-map/?$},
      %r{/a/admin/workspaces/signup},
      %r{/a/signup/ws-setup},
      %r{/a/assets/associate/?$},
      %r{/a/change-details-devops/list},
      %r{/a/change-details-devops/new-and-more-modal},
      %r{/a/[a-z]+/[0-9]+/print$},
      %r{/a/catalog/request-items/[0-9]+/preview},
      %r{/a/federated/sharepoint/edit},
      %r{/a/cloud-assets/take-action?$},
      %r{/a/error-pages/[\w-]+$},
      %r{/a/request-time-off},
      %r{/a/admin/document-templates/[0-9]+/preview},
      %r{/a/agents/[0-9]+/skills/?$},
      %r{/a/agents/[0-9]+/skills/associate?$},
      %r{/a/task-global-search-filter},
    ]

    ESM_LOCAL_MODULES_WITH_BO = %w[custom_objects integrations sources oncall-schedules]

    ESM_LOCAL_MODULES = %w[integrations sources oncall-schedules]
  end
end
