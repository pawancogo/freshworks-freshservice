# frozen_string_literal: true

module Dashboard
  module Constants
    extend self
    WIDGETS_DATA_FIELDS = %w(type)

    SCORECARD_ATTRIBUTES = [:filter_id, :sub_filter_id, :threshold_min, :color, :threshold_alert, :workspace_id, :sub_module_type].freeze
    CHART_ATTRIBUTES = [:category, :sub_module_type, :options].freeze
    AGENT_AVAILABILITY_ATTRIBUTES = [:group].freeze

    VISIBILITY_FIELDS = [visibility: [:visibility, :group_id, :workspace_id]]
    CONFIG_FIELDS = [config_data: [SCORECARD_ATTRIBUTES | CHART_ATTRIBUTES | AGENT_AVAILABILITY_ATTRIBUTES | [{options: {}}]]]
    WIDGETS_ATTRIBUTES_FIELDS = [widgets: [:name, :module_type, :x, :y, :width, :height, :type, :id, :active, :_destroy, :widget_type, CONFIG_FIELDS]]
    INDEX_FIELDS = %w(version format)
    DELETE_FIELDS = SHOW_FIELDS = %w(version format id)
    UPDATE_FIELDS_MY_DASHBOARD = %w(loaded_at) | WIDGETS_ATTRIBUTES_FIELDS
    CLONE_FIELDS = %w(name) | [visibility: [:visibility]]
    SHARED_DASHBOARD_MAX_COUNT = 20

    # Incase if any new widget type  would be added as part of fresh visuals,please consider group changes if agent has any
    # widget_name, widget_id, widget_class, widget_height, widget_width
    WIDGET_MODULES = [
      ['scorecard', 0, 'Dashboard::Widgets::Scorecard', 1, 1],
      ['barchart', 1, 'Dashboard::Widgets::Barchart', 3, 2],
      ['leaderboard', 2, 'Dashboard::Widgets::Leaderboard', 2, 2],
      ['achievement', 3, 'Dashboard::Widgets::Achievement', 3, 2],
      ['es_widget', -1, 'Dashboard::Widgets::EsWidget', 0, 0],
      ['agent_availability', 4, 'Dashboard::Widgets::AgentAvailability', 2, 2],
      ['piechart', 5, 'Dashboard::Widgets::Piechart', 3, 2],
      ['freshvisual', 6, 'Dashboard::Widgets::Freshvisual', 0, 0],
      ['sla', 7, 'Dashboard::Widgets::Sla', 3, 2],
      ['avg_resolution', 8, 'Dashboard::Widgets::AvgResolution', 3, 2],
      ['avg_first_response', 9, 'Dashboard::Widgets::AvgFirstResponse', 3, 2],
      ['approval', 10, 'Dashboard::Widgets::Approval', 1, 1]
    ].deep_freeze

    WIDGET_HEIGHT_MAPPER = Hash[WIDGET_MODULES.map { |m| [m[1], m[3]] }]
    WIDGET_WIDTH_MAPPER = Hash[WIDGET_MODULES.map { |m| [m[1], m[4]] }]

    WIDGET_MODULES_BY_TOKEN = Hash[WIDGET_MODULES.map { |i| [i[1], i[2]] }]
    WIDGET_MODULES_BY_NAME = Hash[WIDGET_MODULES.map { |i| [i[1], i[0]] }]
    WIDGET_MODULES_BY_KLASS = Hash[WIDGET_MODULES.map { |i| [i[0], i[2]] }]

    WIDGET_MODULE_NAMES = WIDGET_MODULES.map(&:first)
    WIDGET_MODULE_TOKEN_BY_NAME = Hash[WIDGET_MODULES.map { |i| [i[0], i[1]] }]

    PARENT_WIDGETS = [WIDGET_MODULE_TOKEN_BY_NAME['es_widget'], WIDGET_MODULE_TOKEN_BY_NAME['freshvisual']]

    COUNT_SEARCH_DOCUMENTS_CONTEXT = [
      [1, %w[ticketanalytics ticketDashboard], 'Helpdesk::Ticket'],
      [2, %w[changeanalytics changeDashboard], 'Itil::Change'],
      [3, %w[problemanalytics problemDashboard], 'Itil::Problem'],
      [4, %w[releaseanalytics releaseDashboard], 'Itil::Release'],
      [5, %w[taskanalytics taskDashboard], 'Itil::ItTask'],
      [6, %w[archiveticket ticketDashboard], 'Helpdesk::Archived::Ticket'],
      [7, %w[onboardinganalytics onboardingDashboard], 'OnboardingRequest'],
      [8, %w[offboardinganalytics offboardingDashboard], 'Offboarding::OffboardingRequest'],
      [9, %w[journeyrequest journeyDashboard], 'Journey::JourneyRequest']
    ].deep_freeze

    COUNT_SEARCH_DOCUMENTS_CONTEXT_BY_MODULE = Hash[COUNT_SEARCH_DOCUMENTS_CONTEXT.map { |m| [m[0], m[1]] }]

    COUNT_DOCUMENTS_BY_MODEL = Hash[COUNT_SEARCH_DOCUMENTS_CONTEXT.map { |m| [m[2], m[1][0]] }]

    JOURNEY_REQUEST_ACTIVITY_JOIN_CLAUSE = 'journeyrequest.display_id:journey_request_id'.freeze
    JOURNEY_ACTIVITY_TYPE = ListView::Configs::Journeys::JourneyRequestActivityConfig::ENTITY_CONFIG[:model_class_name]

    SUB_MODULE_CONTEXT = {
      9 => {
        JOURNEY_ACTIVITY_TYPE => %w[journeyrequestactivity journeyDashboard]
      }
    }.deep_freeze

  WIDGET_COUNT_LIMITATION_PER_PLAN = {
   sprout:         {es_widget: 10, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   blossom:        {es_widget: 15, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   garden:         {es_widget: 15, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   estate:         {es_widget: 20, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   esm:            {es_widget: 20, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   forest:         {es_widget: 20, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   blossomfeb2018: {es_widget: 15, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   gardenfeb2018:  {es_widget: 15, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   estatefeb2018:  {es_widget: 20, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   forestfeb2018:  {es_widget: 20, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   starter:        {es_widget: 15, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   growth:         {es_widget: 15, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   pro:            {es_widget: 20, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   enterprise:     {es_widget: 20, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   core:           {es_widget: 15, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1},
   businessteampro: {es_widget: 15, leaderboard: 1, achievement: 1, agent_availability: 3, freshvisual: 3, approval: 1}
  }

    ES_WIDGETS = WIDGET_MODULE_TOKEN_BY_NAME.slice('scorecard', 'barchart', 'piechart')
    GAMIFICATION_WIDGETS = %w[leaderboard achievement].freeze
    NO_CONFIG_WIDGETS = %w[approval] | GAMIFICATION_WIDGETS
    FRESHVISUAL_WIDGETS = WIDGET_MODULE_TOKEN_BY_NAME.slice('sla', 'avg_resolution', 'avg_first_response')

    MODULE_CONFIG = [
      [1, :ticket, 'ticket'],
      [2, :change, 'change'],
      [3, :problem, 'problem'],
      [4, :release, 'release'],
      [5, :task, 'task'],
      [0, :other, 'other'],
      [6, :archived_ticket, 'ticket'],
      [7, :onboarding, 'onboarding'],
      [8, :offboarding, 'offboarding'],
      [9, :journey, 'journey']
    ].deep_freeze

    MODULE_NAME_VS_TYPE = Hash[MODULE_CONFIG.map { |m| [m[1], m[0]] }]
    MODULE_TYPE_VS_NAME = Hash[MODULE_CONFIG.map { |m| [m[0], m[1]] }]
    MODULE_TYPE_VS_STR_NAME = Hash[MODULE_CONFIG.map { |m| [m[0], m[2]] }]

    # id, name, default
    TASK_FILTERS = [
      ['mytasks', I18n.t('helpdesk.task_dashboard.filter.mytasks'), false]
    ]

    ME_GROUP_ID = -1
    TASK_FILTERS_ID = TASK_FILTERS.map(&:first)

    TASK_OPTIONS = [
      [1, :duetoday],
      [2, :overdue],
      [3, :upcoming],
      [4, :completed]
    ].freeze

    TASK_TYPE_VS_NAME = Hash[TASK_OPTIONS.map { |m| [m[0], m[1]] }]
    TASK_DUE_BY_TYPES_KEYS_BY_TOKEN = Hash[TASK_OPTIONS.map { |i| [i[1], i[0]] }]

    SCORE_CARD_COLOR_CLASS_NAMES = %w[lavender white humming-bird solitude alice-blue deep-sky-navy-blue violet-light-slate-blue lime-yellow-bahia-green san-marino-danube-blue ferra-sandrift-brown]

    WIDGET_INACCESSIBLE = :widget_inaccessible
    WIDGET_ERROR = :widget_error

    SPECIAL_CATEGORIES = {
      'journey_request' => %w(status type requester_id owner_id),
      'journey_activity' => %w(journey_request_status status journey_request_type type assignee_id),
      'journey' => (%w(status type requester_id owner_id) | %w(journey_request_status journey_request_type assignee_id)),
      'onboarding'  => %w(status requester_id),
      'offboarding' => %w(status requester_id)
    }.freeze

    def visibility_fields
      WorkspaceStrategies::Helpers::Dashboard.fetch(:visibility_fields)
    end

    def create_fields
      %w(name) | WIDGETS_ATTRIBUTES_FIELDS | visibility_fields
    end

    def update_fields
      %w(name) | UPDATE_FIELDS_MY_DASHBOARD | visibility_fields
    end

    def scorecard_preview_fields
      %w(filter_id module_type sub_filter_id sub_module_type) | visibility_fields[0][:visibility]
    end

    def barchart_preview_fields
      %w(filter_id module_type category workspace_id sub_module_type options) | visibility_fields[0][:visibility]
    end
    alias_method :piechart_preview_fields, :barchart_preview_fields

    def agent_availability_preview_fields
      %w(group fetch_details) | visibility_fields[0][:visibility]
    end

    def sla_preview_fields
      %w(type group duration) | visibility_fields[0][:visibility]
    end
    alias_method :avg_resolution_preview_fields, :sla_preview_fields
    alias_method :avg_first_response_preview_fields, :sla_preview_fields
  end
end
