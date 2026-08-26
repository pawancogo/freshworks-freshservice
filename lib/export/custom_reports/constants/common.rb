# frozen_string_literal: true

module Export::CustomReports::Constants::Common
  # freshservice application id.
  ANALYTIC_APPLICATION_ID = 1
  MIGRATED_REPORT_NAME_PREFIX = 'Report:'
  CHART_TYPE = [
    [:vertical_bar, 1, 'bar'],
    [:horizontal_bar, 2, 'horizontal_bar'],
    [:line_chart, 3, 'line'],
    [:pie_chart, 4, 'pie']
  ]
  CR_CHART_TYPE_ID = Hash[CHART_TYPE.map { |i| [i[1], i[0]] }]
  ANALYTICS_CHART_TYPE_BY_ID = Hash[CHART_TYPE.map { |i| [i[1], i[2]] }]
  RESOURCE_ID_MAPPING_ANALYTICS = { cmdb: 6, ticket: 13, change: 16 }
  MODULE = [
    # CR module id, Analytics label, Analytics resource
    [1, 'Tickets', 'helpdesk_ticket', 'ticket'],
    [3, 'Changes', 'itil_change', 'change'],
    [5, 'Assets', 'cmdb_config_item', 'cmdb']
  ]
  MODULE_NAME_BY_KEY = Hash[MODULE.map { |i| [i[0], i[3]] }]
  MODULE_LABEL_BY_KEY = Hash[MODULE.map { |i| [i[0], i[1]] }]
  MODULE_PHY_RESOURCE_BY_KEY = Hash[MODULE.map { |i| [i[0], i[2]] }]

  SCHEDULE_WEEKLY_FREQUENCY_DAY_MAPPING = { 0 => :sunday, 1 => :monday, 2 => :tuesday, 3 => :wednesday, 4 => :thursday, 5 => :friday, 6 => :saturday, }

  CR_TIME_PERIODS = [
    [1, 'last', 7, 'DAYS'],
    [2, 'last', 30, 'DAYS'],
    [3, 'last', 90, 'DAYS'],
    [4, 'next', 7, 'DAYS'],
    [5, 'next', 30, 'DAYS'],
    [6, 'next', 90, 'DAYS'],
    [7, 'any_time', nil, nil]
  ]
  TIME_PERIOD_BY_KEY = Hash[CR_TIME_PERIODS.map { |i| [i[0], [i[1], i[2], i[3]]] }]
  IS_ANY_VALUES = ['All Assets', 'All']

  AGGREGATE_FUNCTION_LABEL = {
    sum: 'Sum of',
    count: 'Count of',
    avg: 'Average of'
  }

  BOOLEAN_EQUIVALENT_VALUES = %w[Selected]

  CR_TIMER_TYPES = [
    [1, 'MINUTES'],
    [2, 'HOURS'],
    [3, 'DAYS']
  ]
  CR_TIMER_TYPES_ID_BY_KEY = Hash[CR_TIMER_TYPES.map { |i| [i[0], i[1]] }]

  REPORT_MIGRATION_WORKER_MODES = {
    custom_reports_migration_worker: 1,
    default_reports_migration_worker: 2
  }
end
