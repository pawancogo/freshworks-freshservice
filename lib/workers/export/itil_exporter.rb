class Workers::Export::ItilExporter < Workers::Export::Exporter

  include FormatDates
  DATE_TIME_PARSE = [ :created_at, :due_by, :resolved_at, :updated_at, :closed_at, :planned_start_date, :planned_end_date, :completed_at]
  
  private

  def form_headers
    delete_invisible_fields.collect {|item| strip_formula_injection(@fields[item])}
  end

  def batch_process(headers)
    model = get_export_type_model
    conditions_list = sql_conditions
    joins = send("#{@export_type}_joins", conditions_list)

    @current_account.send(model).where(conditions_list).includes(includes).joins(joins).find_in_batches do |items|
      add_to_records(headers, items) 
    end 
  end

  def get_fields_keys
    @fields.keys
  end

  def export_fields
    flexi_fields = nil
    Sharding.run_on_replica do
      flexi_fields = []
      flexi_fields << @current_account.send("#{@export_type}_fields").category_field if @current_account.features_included?(:default_category)
      flexi_fields.concat(@current_account.send("#{@export_type}_fields").visible.custom_fields)
    end
    csv_headers = Itil::ItilModelExtension.send("#{@export_type}_csv_headers") 
    csv_headers << flexi_fields.collect { |ff| { :label => ff.label, :value => ff.name,
     :type => (ff.field_type == "default_category" ? "nested_field" : ff.field_type), :selected => false, :levels => (ff.nested_levels || []) } }
    csv_headers.flatten!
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
    ActiveRecord::Associations::Preloader.new(records: Array(items), associations: [:department]).call

    items.each do |item|
      record = []
      headers.each do |val|
        data = item.send(val) 
        data = export_datetime_format(data) if (DATE_TIME_PARSE.include?(val.to_sym) || "custom_date".eql?(allowed_fields[val])) and data.present?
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
    all_conditions[0].concat(" INNER JOIN itil_approvals on itil_approvals.approvable_id = itil_changes.id and 
        itil_approvals.approvable_type = 'Itil::Change' and itil_changes.account_id = itil_approvals.account_id")  if conditions_list[0].include?("itil_approvals")
    all_conditions
  end

  def problem_joins(conditions_list)
    all_conditions = [""]
    all_conditions = [states_join(:problem)] if conditions_list[0].include?("itil_problem_states")
    all_conditions[0].concat(cust_fields_join(:problem)) if conditions_list[0].include?("itil_problem_cust_fields")
    all_conditions
  end

  def release_joins(conditions_list)
    all_conditions = [""]
    all_conditions = [states_join(:release)] if conditions_list[0].include?("itil_release_states")
    all_conditions[0].concat(cust_fields_join(:release)) if conditions_list[0].include?("itil_release_cust_fields")
    all_conditions
  end

  def states_join(mod)
    " INNER JOIN itil_#{mod}_states ON itil_#{mod}_states.#{mod}_id = itil_#{mod}s.id AND 
              itil_#{mod}s.account_id = itil_#{mod}_states.account_id"
  end

  def cust_fields_join(mod)
    " INNER JOIN itil_#{mod}_cust_fields ON itil_#{mod}_cust_fields.#{mod}_id = itil_#{mod}s.id
                   and itil_#{mod}_cust_fields.account_id = itil_#{mod}s.account_id"
  end

end