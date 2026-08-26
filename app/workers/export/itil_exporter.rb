class Export::ItilExporter < Export::Exporter

  include Itil::Export::ExportHelper
  include FormatDates
  include Helpdesk::Utils::LocaleMethods

  DATE_TIME_PARSE = [ :created_at, :due_by, :resolved_at, :updated_at, :closed_at, :planned_start_date, :planned_end_date, :completed_at]
  
  private

  def form_headers
    delete_invisible_fields.collect {|item| strip_formula_injection(@fields[item])}
  end

  def batch_process(headers)
    model = get_export_type_model
    conditions_list = sql_conditions
    joins = send("#{@export_type}_joins", conditions_list)
    @current_account.send(model).permissible(@current_user).where(conditions_list).includes(includes)
      .joins(joins).find_in_batches do |items|
        add_to_records(headers, items) 
    end 
  end

  def delete_invisible_fields
    @clean_fields ||= if export_params[:skip_fields_check]
      get_fields_keys.sort
    else
      headers = get_fields_keys
      headers.delete_if { |header_key| !allowed_fields.include?(header_key) }
      headers
    end
  end

  def get_fields_keys
    headers = @fields.keys
    headers.delete(Itil::ItilModelExtension::HEADING)
    headers
  end

  def export_fields
    get_export_fields(@current_account, @export_type)
  end

  def get_export_type_model
    models = {
      :problem => "problems",
      :change => "itil_changes",
      :release => "releases"
    }
    models[@export_type.to_sym]
  end

  def add_to_records(headers, items)
    @no_export_data = false
    @records ||= []
    set_locale
    ActiveRecord::Associations::Preloader.new(records: Array(items), associations: [:department]).call

    items.each do |item|
      record = []
      headers.each do |val|
        value = val.split("__")
        val = value.last
        data = if val.eql?('status_name')
                 item.status_name true
               else
                 @export_type.eql?("change") ? item.field_value(val, :value_as_str) : item.safe_send(val)
               end
        data = CustomTranslate.label(data) if custom_translation_applicable?(val)
        if value.length > 1 #planning section fields
          data = data.try(:description)
        else
          data = export_datetime_format(data) if (DATE_TIME_PARSE.include?(val.to_sym) || "custom_date".eql?(allowed_fields[val])) and data.present?
        end
        record << escape_html(strip_formula_injection(data))
      end
      @records << record
    end
  end

  def sql_conditions
    @sql_conditions ||= begin  
      @index_filter =  @current_account.send("#{@export_type}_filters").new(get_model_name).deserialize_from_params(export_params)        
    end
    # get filter conditions
    sql_conditions = @index_filter.sql_conditions
    add_date_conditions(sql_conditions)
    sql_conditions
  end

  def get_model_name
    model_names = {
        :problem => Itil::Filters::CustomProblemFilter::MODEL_NAME,
        :change => Itil::Filters::CustomChangeFilter::MODEL_NAME,
        :release => Itil::Filters::CustomReleaseFilter::MODEL_NAME
    }
    model_names[@export_type.to_sym]
  end

  def add_date_conditions(sql_conditions)
    sql_conditions[0].concat(%(and itil_#{@export_type}_states.#{export_params[:state_filter]}
       between ? and ?))
    sql_conditions.push(Time.zone.parse(export_params[:start_date]))
    sql_conditions.push(Time.zone.parse(export_params[:end_date]))
  end

  def includes
    ["#{@export_type}_state".to_sym, :itil_module_status, :requester, :group, :owner]
  end

  def change_joins(conditions_list)
    all_conditions = [""]
    all_conditions = [states_join(:change)] if conditions_list[0].include?("itil_change_states")
    all_conditions[0].concat(cust_fields_join(:change)) if conditions_list[0].include?("itil_change_cust_fields")
    all_conditions[0].concat(watcher_join(:change)) if conditions_list[0].include?('itil_watchers.user_id')
    all_conditions[0].concat(additional_data_join(:change)) if conditions_list[0].include?('itil_change_additional_data')
    all_conditions[0].concat(" INNER JOIN itil_approvals on itil_approvals.approvable_id = itil_changes.id and 
        itil_approvals.approvable_type = 'Itil::Change' and itil_changes.account_id = itil_approvals.account_id")  if conditions_list[0].include?("itil_approvals")
    all_conditions
  end

  def problem_joins(conditions_list)
    all_conditions = [""]
    all_conditions = [states_join(:problem)] if conditions_list[0].include?("itil_problem_states")
    all_conditions[0].concat(cust_fields_join(:problem)) if conditions_list[0].include?("itil_problem_cust_fields")
    all_conditions[0].concat(additional_data_join(:problem)) if conditions_list[0].include?('itil_problem_additional_data')
    all_conditions[0].concat(watcher_join(:problem)) if conditions_list[0].include?('itil_watchers.user_id')
    all_conditions
  end

  def release_joins(conditions_list)
    all_conditions = [""]
    all_conditions = [states_join(:release)] if conditions_list[0].include?("itil_release_states")
    all_conditions[0].concat(cust_fields_join(:release)) if conditions_list[0].include?("itil_release_cust_fields")
    all_conditions[0].concat(additional_data_join(:release)) if conditions_list[0].include?('itil_release_additional_data')
    all_conditions[0].concat(watcher_join(:release)) if conditions_list[0].include?('itil_watchers.user_id')
    all_conditions
  end

  def watcher_join(mod)
    " INNER JOIN itil_watchers ON itil_watchers.watchable_id = itil_#{mod}s.id AND
          itil_watchers.watchable_type = 'Itil::#{mod.capitalize}' AND
          itil_#{mod}s.account_id = itil_watchers.account_id"
  end

  def states_join(mod)
    " INNER JOIN itil_#{mod}_states ON itil_#{mod}_states.#{mod}_id = itil_#{mod}s.id AND 
              itil_#{mod}s.account_id = itil_#{mod}_states.account_id"
  end

  def cust_fields_join(mod)
    " INNER JOIN itil_#{mod}_cust_fields ON itil_#{mod}_cust_fields.#{mod}_id = itil_#{mod}s.id
                   and itil_#{mod}_cust_fields.account_id = itil_#{mod}s.account_id"
  end

  def additional_data_join(mod)
    " INNER JOIN itil_#{mod}_additional_data ON itil_#{mod}_additional_data.#{mod}_id = itil_#{mod}s.id
                   and itil_#{mod}_additional_data.account_id = itil_#{mod}s.account_id"
  end

  def custom_translation_applicable?(val)
    allowed_fields[val].eql?('custom_dropdown') || allowed_fields[val]&.starts_with?('nested_') || val.eql?('change_type_name')
  end
end