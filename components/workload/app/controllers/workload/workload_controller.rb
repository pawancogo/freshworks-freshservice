# frozen_string_literal: true

class Workload::WorkloadController < Workload::ApplicationController
  include GlobalOnlyModuleValidationConcern
  include Workload::Constants
  include WorkloadHelper
  include Workload::EntityListActions
  include Change::ChangeEventHelper
  include Helpdesk::Utils::LocaleMethods

  skip_before_action :before_load_object, :load_object, :after_load_object
  skip_before_action :check_privilege, only: %i[event_callback import_fr_planning_data fr_planning_data]
  skip_before_action :validate_workload_feature, only: %i[project_tasks tickets changes problems releases tasks entity_metrics fr_planning_data]
  before_action :check_pcr_feature, only: %i[changes problems releases]
  before_action :allocations_levels, only: :allocations
  before_action :validate_period, only: %i[allocations tickets changes problems releases tasks entity_metrics]
  before_action :validate_workload_params, only: %i[tickets changes problems releases tasks project_tasks]
  before_action :validate_entity_metrics_params, only: :entity_metrics
  before_action :validate_filter_params, only: %i[changes]
  before_action :set_locale, only: [:tasks]
  before_action :transform_query_hash, :load_filtered_entities, only: %i[tickets changes problems releases tasks]
  before_action :render_count, if: :count_only?, only: %i[tickets changes problems releases tasks]

  def allocations
    resources = ResourceCalendar.where(allocation_params)
    grouped_data = resources.group(:user_id).group(:day).select('COUNT(*) as item_count, user_id as user_id,day as day, SUM(effort) AS effort').to_a.group_by { |r| r.user_id }
    @response_data = { user_allocations: compose_user_allocations(grouped_data) }
    render '/response'
  end

  def event_callback
    whitelisted_event = whitelist_event
    return render_request_error(:bad_request, 400) if whitelisted_event.nil?
    send("handle_#{whitelisted_event.to_s}".to_sym)
  end

  def tickets
    @response_data = { tickets: Ticket::TicketBlueprint.render_as_hash(@entities.includes(:schema_less_ticket, :responder), { view: :gantt, include_attrs: params[:include]&.split(','), effort_per_day_hash: @effort_per_day_hash }), meta: @meta }
    render '/response'
  end

  def changes
    if params.key?(:filter)
      @response_data = @include_changes ? { changes: Change::ChangeBlueprint.render_as_hash(@entities.includes(:owner, :custom_field), { view: :gantt, include_attrs: params[:include]&.split(','), effort_per_day_hash: @effort_per_day_hash }), meta: @meta } : { changes: [], meta: { has_next: false, offset: 0 }}
      change_windows = change_window_filter
      @response_data.merge!({ cab_meeting: change_windows[:cab_meeting] || [], blackout_window: change_windows[:blackout_window] || [], maintenance_window: change_windows[:maintenance_window] || []})
    else
      @response_data = { changes: Change::ChangeBlueprint.render_as_hash(@entities.includes(:owner, :custom_field), { view: :gantt, include_attrs: params[:include]&.split(','), effort_per_day_hash: @effort_per_day_hash }), meta: @meta }
    end
    render '/response'
  end

  def problems
    @response_data = { problems: Problem::ProblemBlueprint.render_as_hash(@entities.includes(:owner), { view: :gantt, include_attrs: params[:include]&.split(','), effort_per_day_hash: @effort_per_day_hash }), meta: @meta}
    render '/response'
  end

  def releases
    @response_data = { releases: Release::ReleaseBlueprint.render_as_hash(@entities.includes(:owner), { view: :gantt, include_attrs: params[:include]&.split(','), effort_per_day_hash: @effort_per_day_hash }), meta: @meta }
    render '/response'
  end

  def tasks
    @response_data = { tasks: Itil::ItTaskBlueprint.render_as_hash(@entities.includes(:owner), { view: :gantt, group_ids: User.current.agent_groups.pluck(:group_id), include_attrs: params[:include]&.split(','), effort_per_day_hash: @effort_per_day_hash }), meta: @meta }
    render '/response'
  end

  def project_tasks
    return render_request_error(:access_denied, 403) unless Account.current.fr_pm_enabled?
    if count_only?
      @response_data = { response: { count: Integrations::Freshrelease::Client.new.workload_issues_count(params) } }
    else
      @response_data = Integrations::Freshrelease::Client.new.workload_issues(params)
      append_task_owner
      append_effort_per_day if include_effort_per_day?
    end
    render '/response'
  end

  def entity_metrics
    metrics = {}
    @entity_types.each do |entity_type|
      module_association = WLM_ACTION_RELATION_MAP[entity_type]
      next unless module_association
      @entities = Account.current.send(module_association).where(deleted: false)
      @entities = @entities.joins(:schema_less_ticket) if module_association == :tickets
      filter_by_user_ids(module_association)
      filter_by_date_range(module_association)
      metrics[entity_type] = @entities.permissible(User.current).count
    end
    metrics[:project_tasks] = Integrations::Freshrelease::Client.new.workload_issues_count(params) if @entity_types.include?(:project_tasks) && User.current.pm_access?
    @response_data = metrics
    render '/response'
  end

  def import_fr_planning_data
    SidekiqWorker.enqueue(Workload::ImportFrHistoricalDataWorker, { s3_file_path: params[:s3_file_path] })
    @response_data = { success: true }
    render '/response'
  end

  def fr_planning_data
    SidekiqWorker.enqueue(Workload::DeleteFrHistoricalDataWorker, {})
    @response_data = { success: true }
    render '/response'
  end

  private

  def update_params
    params.require(:workload).permit(:entity_id, :owner_id, :start_date, :end_date, :effort, :state, :updated_at, :event_type, :issue_type_level)
  end

  def handle_issue_update
    issue_event_handler do
      Workload::ConstructResourceCalendar.new.perform(resource_calendar_args('ProjectTask')) if required_attributes_present? &&
                                                                                                update_params['state'] != 'deleted' &&
                                                                                                update_params['issue_type_level'] == 'standard'
    end
  end
  alias :handle_issue_create :handle_issue_update

  def handle_issue_destroy
    issue_event_handler {}
  end

  def already_updated?
    last_update = ResourceCalendar.find_by(entity_id: update_params[:entity_id], entity_type: 'ProjectTask')&.updated_at
    @response_data = { message: 'Resource calendar update skipped due to race condition' }
    return true if last_update.present? && last_update > update_params[:updated_at].to_datetime
    false
  end

  def issue_event_handler
    return render '/response', status: :ok if already_updated?
    ResourceCalendar.where(entity_id: update_params[:entity_id], entity_type: 'ProjectTask').delete_all
    yield
    @response_data = { message: 'Resource calendar updated' }
    render '/response', status: :ok
  end

  def required_attributes_present?
    update_params['owner_id'].present? && (update_params['start_date'].present? || update_params['end_date'].present?)
  end

  def allocation_params
    query_params = {}
    query_params[:user_id] = whitelist_user_params
    period = params[:period].split(',')
    query_params[:day] = period.first.to_date..period.second.to_date
    query_params[:entity_type] = whitelisted_entity_types(params[:entity_type].split(',').map(&:camelcase))
    query_params
  end

  def whitelisted_entity_types(entity_types)
    entity_types_in_query = entity_types.map { |entity_type| WLM_ENTITY_TYPE_CLASS_MAP[entity_type.to_sym] }
    entity_types_in_query.compact
  end

  def validate_period
    period = params[:period]&.split(',')
    return render_request_error(:bad_request, 400) if period.blank? || period.length != 2 || invalid_date?(period)
  end

  def invalid_date?(period)
    begin
      start_date = DateTime.iso8601(period.first)
      end_date = DateTime.iso8601(period.second)
      return true if end_date < start_date
      (start_date..end_date).count > DATE_RANGE_LIMIT
    rescue
      true
    end
  end

  def whitelist_user_params
    user_ids = params[:user_ids].split(',')
    permitted_members(user_ids)
  end

  def validate_workload_params
    user_ids = params[:user_ids]&.split(',')
    group_ids = params[:group_ids]&.split(',')
    planned = params[:planned]
    return render_request_error(:bad_request, 400) if (user_ids.blank? && group_ids.blank?) || (planned.present? && %w[true false].exclude?(planned))
  end

  def validate_entity_metrics_params
    begin
      user_ids = entity_list_params[:user_ids]
      @entity_types = WLM_ACTION_RELATION_MAP.keys & params[:entity_types].split(',').map { |entity_type| entity_type.pluralize.underscore.to_sym }
      return render_request_error(:bad_request, 400) if user_ids.blank? && @entity_types.blank?
    rescue
      return render_request_error(:bad_request, 400)
    end
  end

  def compose_user_allocations(grouped_data)
    user_allocations = []
    users = User.where(id: grouped_data.keys).includes(:business_calendar)
    user_calendar_map = {}
    users.each  do |user|
      user_calendar_map[user.id] = user.business_calendar
    end
    grouped_data.each do |user_id, allocations|
      obj = {}
      obj[:user_id] = user_id
      obj[:allocations] = compose_day_wise_allocation(allocations, user_calendar_map[user_id])
      user_allocations << obj
    end
    user_allocations
  end

  def compose_day_wise_allocation(grouped_data, business_config)
    user_allocations = []
    allocations = {}
    grouped_data.each do |object|
      allocations = {}
      allocations[:allocation_minutes] = object.effort
      allocations[:item_count] = object.item_count
      allocations[:date] = object.day
      allocation_metrics_hash = allocation_metrics(object, business_config)
      allocations[:percentage] = allocation_metrics_hash[:percentage]
      allocations[:status] = allocation_metrics_hash[:status]
      allocations[:available_hours] = allocation_metrics_hash[:available_hours]
      allocations[:available_percentage] = allocation_metrics_hash[:available_percentage]
      user_allocations << allocations
    end
    user_allocations
  end

  def resource_calendar_args(entity_type)
    {
      entity_id: update_params['entity_id'].to_i,
      planned_start_date: update_params['start_date'],
      planned_end_date: update_params['end_date'],
      entity_type: entity_type,
      owner_id: update_params['owner_id'].to_i,
      effort: update_params['effort'].to_i,
      account_id: Account.current.id
    }
  end

  def append_effort_per_day
    issue_ids = @response_data[:issues].map { |issue| issue[:id] }
    task_effort_map = ResourceCalendar.where(entity_id: issue_ids, entity_type: WLM_ACTION_CLASS_MAP[action], day: entity_list_params[:start_date]).map { |allocation_data| [allocation_data.entity_id, allocation_data.effort] }.to_h
    @response_data[:issues].each do |issue|
      issue[:effort_per_day] = task_effort_map[issue[:id]]
    end
  end

  def check_pcr_feature
    return render_request_error(:access_denied, 403) unless Account.current.features_included?(:itil_modules)
  end

  def whitelist_event
    WLM_EVENTS[update_params[:event_type].to_sym]
  end

  def append_task_owner
    users = User.where(id: @response_data[:issues].map { |issue| issue[:fs_owner_id] }.compact.uniq)
    serialized_users_hash = {}
    users.each do |user|
      serialized_users_hash[user.id] = UserBlueprint.render_as_hash(user, view: :people_filter)
    end
    @response_data[:issues].each do |issue|
      issue[:fs_owner] = serialized_users_hash[issue[:fs_owner_id]] if issue[:fs_owner_id].present?
    end
  end

  def cname_params
    params.dup
  end

  def transform_query_hash
    query_hash = params[:data_hash] || params[:query_hash]
    return if query_hash.blank?
    if action == :changes
      transformed_query_hash = Change::ChangeFilterQueryHash.new(JSON.parse(query_hash)).to_system_format
    else
      transformed_query_hash = ::Ticket::TicketFilterQueryHash.new(JSON.parse(query_hash)).to_system_format
    end
    @include_changes = true if params[:filter] && params[:filter].split(',').include?('itil_changes')
    params[:filter] = params[:filter].split(',').reject { |filter| filter == 'itil_changes' }.join(',') if params[:filter].present?
    params[:data_hash] = transformed_query_hash
  end

  def render_count
    @response_data = { response: { count: @entities.count } }
    render '/response'
  end
end
