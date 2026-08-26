# frozen_string_literal: true

module Workload::Constants
  DATE_RANGE_LIMIT = 60

  ALLOWED_SCOPES = %i[unresolved]

  WLM_ENTITY_ACCOUNT_ASSOCIATIONS = %i[tickets problems itil_changes itil_tasks releases].freeze

  WLM_USER_FIELDS = [:business_calendar_id]
  WLM_EVENTS = { issue_update: :issue_update, issue_destroy: :issue_destroy, issue_create: :issue_create }.freeze
  ENTITIES_FILTERS = ['Helpdesk::Filters::CustomTicketFilter', 'Itil::Filters::CustomProblemFilter', 'Itil::Filters::CustomChangeFilter', 'Itil::Filters::CustomItTaskFilter', 'Itil::Filters::CustomReleaseFilter']
  DUE_BY_COLUMN_MAP = { tickets: :due_by, problems: :due_by, releases: :planned_end_date, changes: :planned_end_date, tasks: :due_date }

  # TODO refer the constants by keys, if someone adds a new key by mistake in middle this will be impacted

  WLM_ENTITY_TYPE_CLASS_MAP = {
    'Ticket': :'Helpdesk::Ticket',
    'Problem': :'Itil::Problem',
    'Change': :'Itil::Change',
    'Task': :'Itil::ItTask',
    'Release': :'Itil::Release',
    'ProjectTask': :ProjectTask
  }

  WLM_ENTITY_TYPE_MAPPINGS = [
     [ :Ticket, :tickets],
     [ :Problem, :problems],
     [ :Change, :changes],
     [ :Task, :itil_tasks],
     [ :Release, :releases],
     [ :ProjectTask, :project_tasks]
    ]

  WLM_ENTITY_TYPE_BY_RELATION = Hash[WLM_ENTITY_TYPE_CLASS_MAP.values.each_with_index
                                                              .map { |entity_class, i| [entity_class, WLM_ENTITY_ACCOUNT_ASSOCIATIONS[i]] } ]

  WLM_ACTION_RELATION_MAP = Hash[WLM_ENTITY_TYPE_CLASS_MAP.keys.each_with_index
                                                          .map { |action, i| [action.to_s.pluralize.underscore, WLM_ENTITY_ACCOUNT_ASSOCIATIONS[i]] } ].symbolize_keys

  ENTITIES_FILTER_MAPPING = Hash[WLM_ENTITY_TYPE_CLASS_MAP.keys.each_with_index
                                                          .map { |action, i| [action.to_s.pluralize.underscore, ENTITIES_FILTERS[i]] } ].symbolize_keys
  WLM_ASSIGNMENT_METRICS_ACTION_MAP = Hash[WLM_ENTITY_TYPE_MAPPINGS.map { |i| [i[0].to_s.pluralize.underscore, i[1]] }].symbolize_keys

  WLM_ACTION_CLASS_MAP = {
    tickets: :'Helpdesk::Ticket',
    problems: :'Itil::Problem',
    changes: :'Itil::Change',
    tasks: :'Itil::ItTask',
    releases: :'Itil::Release',
    project_tasks: :ProjectTask
  }

  ALLOCATION_STATUS = {
    over_allocated: 1,
    optimally_allocated: 2,
    under_allocated: 3
  }

  DEFAULT_WORKLOAD_SETTINGS = {
    allocation_levels: {
      low_workload: {
        percentage: 80,
        inclusive: false
      },
      high_workload: {
        percentage: 100,
        inclusive: false
      }
    }
  }.deep_freeze

  ALLOCATION_LIMIT = 100

  BASE_WORKING_HOURS = 9.0

  private

  def allocation_metrics(object, business_config)
    return { percentage: 0, status: ALLOCATION_STATUS[:underallocated], available_hours: working_hours(object.day, business_config), available_percentage: 100 } if object.effort.zero?
    percentage = fetch_allocation_percentage(object.effort, object.day, business_config)
    { percentage: percentage, status: fetch_allocation_status(percentage)}.merge(available_hours_and_percentage(object, business_config))
  end

  def fetch_allocation_percentage(effort, day, business_config)
    ((effort / working_hours(day, business_config)) * 100).to_i
  end

  def allocations_levels
    allocation_levels = current_account.get_wlm_config[:workload_settings][:allocation_levels]
    low_workload_percent = allocation_levels[:low_workload][:inclusive] ? allocation_levels[:low_workload][:percentage] + 1 : allocation_levels[:low_workload][:percentage]
    high_workload_percent = allocation_levels[:high_workload][:inclusive] ? allocation_levels[:high_workload][:percentage] : allocation_levels[:high_workload][:percentage] + 1
    @allocation_levels = { low_percent: low_workload_percent, high_percent: high_workload_percent }
  end

  def available_hours_and_percentage(object, business_config)
    available_hours = working_hours(object.day, business_config) - object.effort
    return { available_hours: 0, available_percentage: 0 } if available_hours < 0
    { available_hours: available_hours, available_percentage: fetch_allocation_percentage(available_hours, object.day, business_config) }
  end

  def fetch_allocation_status(percentage)
    if percentage < @allocation_levels[:low_percent]
      ALLOCATION_STATUS[:under_allocated]
    elsif percentage < @allocation_levels[:high_percent]
      ALLOCATION_STATUS[:optimally_allocated]
    else
      ALLOCATION_STATUS[:over_allocated]
    end
  end

  def working_hours(day, business_config)
    return (BASE_WORKING_HOURS * 60) unless Time.workday?(day, business_config)

    (Time.end_of_workday(day, business_config) - Time.beginning_of_workday(day, business_config)) / 60
  end
end
