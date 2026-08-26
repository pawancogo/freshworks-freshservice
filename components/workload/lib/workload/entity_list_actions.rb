# frozen_string_literal: true

module Workload::EntityListActions
  include Workload::Constants
  include PaginationCommonMethods

  ALLOWED_FILTER_CONDITIONS = %i[status priority planned due_by planned_end_date]

  private

  def load_filtered_entities
    @entities = Account.current.send(WLM_ACTION_RELATION_MAP[action]).where(deleted: false)
    @entities = @entities.joins(:schema_less_ticket) if action == :tickets
    filter_by_scope if params[:scope].present?
    filter_by_query_hash if params[:query_hash].present?
    filter_by_user_ids if entity_list_params[:user_ids].present?
    @entities = @entities.filter_records(params: params.except(:include), filter: ENTITIES_FILTER_MAPPING[action]) if params[:data_hash].present?
    filter_by_group_ids if entity_list_params[:group_ids].present?
    filter_by_date_range
    filter_by_planned(action) if params[:planned].present?
    sort_entites
    @entities = @entities.permissible(User.current)
    @entities = tasks_from_non_deletd_parents if action == :tasks
    return if count_only?
    @entities = @entities.limit(per_page + 1).offset(entity_list_params[:offset])
    set_entities_meta
    initialize_effort_per_day if include_effort_per_day?
  rescue
    return render_request_error(:bad_request, 400)
  end

  def filter_by_user_ids(module_association = action)
    return if params['data_hash'].present?
    agent_column = agent_column_name(module_association)
    return @entities = @entities.where(agent_column => nil) if entity_list_params[:user_ids].map(&:to_i).first == 0
    @entities = @entities.where(agent_column => entity_list_params[:user_ids])
  end

  def filter_by_group_ids
    return if params['data_hash'].present?
    return if entity_list_params[:group_ids].map(&:to_i).first == -1
    @entities = @entities.where(group_id: entity_list_params[:group_ids])
  end

  def filter_by_date_range(module_association = action)
    start_date = entity_list_params[:start_date]
    end_date = entity_list_params[:end_date]
    return filter_by_due_by(module_association, start_date, end_date) if params[:due_by]
    filter_by_planning_fields(module_association, start_date, end_date)
  end

  def filter_by_planned(entity_type)
    return @entities = @entities.where(planned: entity_list_params[:planned]) unless entity_type == :tickets
    @entities = @entities.where("helpdesk_schema_less_tickets.boolean_tc04 = ?", entity_list_params[:planned])
  end

  def sort_entites
    return @entities = @entities.order(:planned_start_date, :planned_effort) unless action == :tickets
    @entities = @entities.order('helpdesk_schema_less_tickets.datetime_tc02', 'helpdesk_schema_less_tickets.int_tc03')
  end

  def entity_list_params
    period = params[:period].split(',')
    @entity_list_params ||= begin
      query_params = {}
      query_params[:start_date] = period.first
      params[:start_date] = period.first
      query_params[:end_date] = period.second
      params[:end_date] = period.second
      query_params[:user_ids] = params[:user_ids]&.split(',')
      query_params[:group_ids] = params[:group_ids]&.split(',')
      query_params[:planned] = params[:planned].to_bool if params[:planned].present?
      query_params[:offset] = params[:offset].to_i
      query_params
    end
  end

  def set_entities_meta
    @meta = {}
    count = @entities.length
    @meta[:has_next] = (count == (per_page + 1))
    @meta[:offset] = entity_list_params[:offset] + (count - 1)
  end

  def filter_by_scope
    @entities = @entities.send(:excluded_tasks) if action == :tasks && Account.current.new_gen_pm_enabled?
    @entities = @entities.send(params[:scope].to_sym) if ALLOWED_SCOPES.include?(params[:scope].to_sym)
  end

  def filter_by_query_hash
    @entities = @entities.where(compose_sql_from_query_hash)
  end

  def include_effort_per_day?
    return false if params[:include].blank?
    params[:include].split(',').include?('effort_per_day')
  end

  def initialize_effort_per_day
    owner = Account.current.all_users.find(entity_list_params[:user_ids].first.to_i)
    day = entity_list_params[:start_date].to_datetime.in_time_zone(owner.time_zone)
    @effort_per_day_hash = ResourceCalendar.where(entity_id: @entities.ids, entity_type: WLM_ACTION_CLASS_MAP[action], day: day).map { |allocation_data| [allocation_data.entity_id, allocation_data.effort] }.to_h
  end

  def tasks_from_non_deletd_parents
    task_ids_from_non_deletd_parents = @entities.excluded_tasks.includes(:taskable).each_with_object([]) do |entity, task_ids|
      task_ids << entity.id if entity.taskable.deleted == false
      task_ids
    end
    Account.current.itil_tasks.where(id: task_ids_from_non_deletd_parents)
  end

  def filter_by_due_by(module_association, start_date, end_date)
    @entities = @entities.where("#{DUE_BY_COLUMN_MAP[module_association]} between ? and ?", start_date, end_date)
  end

  def filter_by_planning_fields(module_association, start_date, end_date)
    query = "(planned_start_date <= ? and planned_end_date >= ?) or (planned_start_date between ? and ?) or (planned_end_date between ? and ?)" unless module_association == :tickets
    query ||= "(helpdesk_schema_less_tickets.datetime_tc02 <= ? and helpdesk_schema_less_tickets.datetime_tc03 >= ?) or (helpdesk_schema_less_tickets.datetime_tc02 between ? and ?) or (helpdesk_schema_less_tickets.datetime_tc03 between ? and ?)"
    @entities = @entities.where(query, end_date, start_date, start_date, end_date, start_date, end_date)
  end

  def compose_sql_from_query_hash
    sql_conditions = []
    query_hash = JSON.parse(params[:query_hash])
    query_hash.each do |query|
      condition = whitelist_filter_condition(query['condition'])
      next if condition.blank?
      sql_query = build_query(condition, query['operator'], query['value'])
      next if sql_query.nil?
      sql_conditions << sql_query
    end
    [sql_conditions.join(' AND ')]
  end

  def build_query(condition, operator, values)
    case operator
    when 'is_in'
      return sql_query_for_planned(values) if condition == 'planned'
      return unresolved_entities_query(condition, values) if condition == 'status' && values.include?(Itil::ApiItilConstants::UNRESOLVED_STATUS_FILTER)
      ActiveRecord::Base.send(:sanitize_sql_array, ["#{condition} IN (?)", values])
    when 'due_by_op'
      due_by_op_query(condition, values)
    when 'is_greater_than'
      column_name = condition_column_name(condition)
      return ["#{column_name} >= '#{::Time.zone.now.beginning_of_day.to_fs(:db)}' and #{column_name} <= '#{::Time.zone.now.end_of_day.to_fs(:db)}' " ] if values == 'today'
      return ["#{column_name}  < '#{::Time.zone.now}'"] if values == 'overdue'
      ActiveRecord::Base.send(:sanitize_sql_array, ["#{column_name} > ?", values])
    else
      nil
    end
  end

  def whitelist_filter_condition(condition)
    return condition if ALLOWED_FILTER_CONDITIONS.include?(condition.to_sym)
  end

  def sql_query_for_planned(values)
    ActiveRecord::Base.send(:sanitize_sql_array, ["#{planned_column_name} = ?", values.first.to_bool])
  end

  def planned_column_name
    return 'helpdesk_schema_less_tickets.boolean_tc04' if action == :tickets
    'planned'
  end

  def condition_column_name(condition)
    return 'helpdesk_schema_less_tickets.datetime_tc03' if action == :tickets && condition == 'planned_end_date'
    condition
  end

  def agent_column_name(association)
    (association == :tickets) ? :responder_id : :owner_id
  end

  # needs to be removed after extend the gantt APIs from filter
  def get_due_by_con(condition, val)
    eight_hours = ::Time.zone.now + 8.hours
    due_by_hash = { TicketConstants::DUE_BY_TYPES_KEYS_BY_TOKEN[:all_due] => "#{condition} <= '#{::Time.zone.now.to_fs(:db)}'",
      TicketConstants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_today] => "#{condition} >= '#{::Time.zone.now.beginning_of_day.to_fs(:db)}' and #{condition} <= '#{::Time.zone.now.end_of_day.to_fs(:db)}' ",
      TicketConstants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_tomo] => "#{condition} >= '#{::Time.zone.now.tomorrow.beginning_of_day.to_fs(:db)}' and #{condition} <= '#{::Time.zone.now.tomorrow.end_of_day.to_fs(:db)}' ",
      TicketConstants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_next_eight] => "#{condition} >= '#{::Time.zone.now.to_fs(:db)}' and #{condition} <= '#{eight_hours.to_fs(:db)}' "
    }
    due_by_hash[val.to_i]
  end

  def unresolved_tasks_query(condition, values)
    return nil if values.include?(Task::Status::COMPLETED) # status filter need not to be applied when all unresolved and completed are chosen together
    ActiveRecord::Base.send(:sanitize_sql_array, ["#{condition} NOT IN (?)", Task::Status::COMPLETED])
  end

  def unresolved_tickets_query(condition)
    ActiveRecord::Base.send(:sanitize_sql_array, ["#{condition} IN (?)", Itil::Status.unresolved_statuses(Account.current, action.to_s.singularize).join(",")])
  end

  def unresolved_itil_entities(condition)
    ActiveRecord::Base.send(:sanitize_sql_array, ["#{condition} IN (?)", Helpdesk::TicketStatus::unresolved_statuses(Account.current)])
  end

  def unresolved_entities_query(condition, values)
    return unresolved_tasks_query(condition, values) if action == :tasks
    return unresolved_tickets_query(condition) if action == :tickets
    return unresolved_itil_entities(condition)
  end

  def due_by_op_query(condition, values)
    cond_str = ""
    values.map(&:to_i).each do |val|
      cond_str += " (#{get_due_by_con(condition, val)}) ||"
    end
    "#{cond_str.chomp("||")}"
  end

  def count_only?
    params[:only].eql?('count')
  end
end
