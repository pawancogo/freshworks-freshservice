# frozen_string_literal: true

class Export::CalendarExporter < Export::ItilExporter
  include Itil::Export::ExportHelper
  include FormatDates

  DATE_TIME_PARSE = [ :created_at, :due_by, :resolved_at, :updated_at, :closed_at, :planned_start_date, :planned_end_date, :completed_at]
  CALENDAR_MODULES = { itil_changes: :itil_changes, maintenance_window: :change_windows, blackout_window: :change_windows, cab_meeting: :change_windows}

  private

  def initialize_params
    super
    @event_types = []
    @start_date, @end_date = export_params[:start_date], export_params[:end_date]
    @models = export_params.delete(:filter)
  end

  def export_data(records = [])
    @no_export_data = true
    @records = records
    batch_process
    @records
  end

  def batch_process
    # models are ['itil_changes', 'maintenance_window', 'blackout_window', 'cab_meeting']
    # modules are [ :itil_changes, :change_windows]
    get_export_type_model
    @modules.each do |model|
      module_name = model.to_s.singularize
      event_name = "#{module_name}_event"
      if calendar_export_v2?(module_name)
        convert_filter_hash
        es_data = Change::CalendarExport::Ics.new(export_params, @start_date, @end_date).fetch_es_items
        if es_data.present?
          @records.concat(es_data)
          @no_export_data = false
        end
      else
        calendar_export_basic(model, module_name, event_name)
      end
    end
  end

  def calendar_export_basic(model, module_name, event_name)
    conditions_list = safe_send("#{module_name}_conditions")
      includes, joins, selected = included_modules(model), safe_send("#{module_name}_joins", conditions_list), select_fields(model)
      scoper(model).where(conditions_list).includes(includes)
        .joins(joins).select(selected).find_in_batches do |items|
        add_to_records(items, event_name)
    end
  end

  def calendar_export_v2?(module_name)
    module_name == 'itil_change'
  end

  def scoper(module_name)
    return @current_account.safe_send(module_name).permissible(@current_user).visible if module_name == :itil_changes
    @current_account.safe_send(module_name)
  end

  def get_export_type_model
    @modules = @models.map do |model|
      model = model.to_sym
      @event_types << Itil::ChangeEvent::EVENT_TYPES[model] unless model == :itil_changes
      CALENDAR_MODULES[model]
    end.uniq
  end

  def add_to_records(items, event_name)
    @no_export_data = false
    items.each do |item|
      @records << safe_send(event_name, item)
    end
  end

  def itil_change_event(item)
    summary = "#CHN #{item.display_id} - #{item.subject}"
    { start: item.planned_start_date, end: item.planned_end_date, summary: summary, description: item.description }
  end

  def change_window_event(item)
    summary = "#{Itil::ChangeEvent::EVENT_TYPES_ID_TO_VAL[item.event_type].to_s.titleize} - #{item.name}"
    { start: item.start_time, end: item.end_time, summary: summary, description: item.description }
  end

  def itil_change_conditions
    system_format = Change::ChangeFilterQueryHash.new(JSON.parse(export_params[:data_hash])).to_system_format
    export_params[:data_hash] = system_format.to_json
    index_filter = @current_account.change_filters.new(Itil::Filters::CustomChangeFilter::MODEL_NAME).deserialize_from_params(export_params)
    sql_conditions = index_filter.sql_conditions
    sql_conditions[0].concat(%( AND itil_changes.change_window_id is null AND (DATEDIFF(itil_changes.planned_start_date,?) * DATEDIFF(?,itil_changes.planned_end_date)) >= 0))
    sql_conditions << @end_date << @start_date
  end

  def convert_filter_hash
    if export_params[:data_hash].present?
      export_params[:data_hash] = convert_to_system_format(:data_hash)
    elsif export_params[:advanced_data_hash].present?
      export_params[:advanced_data_hash] = convert_to_system_format(:advanced_data_hash)
    end
  end

  def convert_to_system_format(query_hash_key)
    system_format = Change::ChangeFilterQueryHash.new(JSON.parse(export_params[query_hash_key]), @current_account, query_hash_key == :advanced_data_hash).to_system_format
    system_format.to_json
  end

  def change_window_conditions
    ['(DATEDIFF(start_time,?) * DATEDIFF(?,end_time)) >= 0 AND itil_change_events.event_type in (?)', @end_date, @start_date, @event_types]
  end

  def itil_change_joins(conditions_list)
    all_conditions = ['']
    all_conditions = [states_join(:change)] if conditions_list[0].include?('itil_change_states')
    all_conditions[0] += cust_fields_join(:change) if conditions_list[0].include?('itil_change_cust_fields')
    approval_join(all_conditions, conditions_list[0])
  end

  def approval_join(transformed_conditions, conditions)
    transformed_conditions[0] += ' INNER JOIN itil_approvals on itil_approvals.approvable_id = itil_changes.id and
        itil_approvals.approvable_type = \'Itil::Change\' and itil_changes.account_id = itil_approvals.account_id' if conditions.include?('itil_approvals')
    transformed_conditions
  end

  def change_window_joins(_conditions)
    %(INNER JOIN itil_change_events on itil_change_events.id = itil_change_windows.change_event_id and itil_change_events.account_id = itil_change_windows.account_id)
  end

  def included_modules(module_name)
    :change_body if module_name == :itil_changes
  end

  def select_fields(module_name)
    ['itil_change_windows.id', :start_time, :end_time, :name, :description, :event_type] unless module_name == :itil_changes
  end
end
