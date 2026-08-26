module Itil::Search::ItilSearch
  include Search::TicketSearch

  CREATED_WITHIN_VALUES = [
    [ :today,            'today',             "today" ],
    [ :this_week,        'seven_days',         "week" ],
    [ :this_month,       'thirty_days',       "month" ],
    [ :two_months,       'two_months',   "two_months" ], 
    [ :six_months,       'six_months',   "six_months" ],
    [ :set_date,         'set_date',       "set_date" ]
  ]

  CREATED_AT_OPTIONS = CREATED_WITHIN_VALUES.map { |i| [i[2], i[1]] }

	def show_options(column_order,columns_keys_by_token,columns_option)
   	@show_options ||= begin
    defs = []
    defs = default_fields(column_order,columns_keys_by_token,columns_option, defs, 0)
    defs = default_category_field(defs,defs.size,"#{cname}_fields","nested_fields") if Account.current.features_included?(:default_category)
    defs = custom_dropdown_fields("custom_#{cname}_dropdown_fields_from_cache",defs, defs.size)
    defs = custom_lookup_fields(defs, defs.size) if cname.eql?('change')
    defs = custom_nested_fields("nested_fields","#{cname}_nested_fields_from_cache","flexifield_def_entry", defs, defs.size)
    defs = custom_date_fields("custom_#{cname}_date_fields_from_cache", defs, defs.size)
    defs
 		end
  end

  def custom_date_fields(date_fields, defs, i)
    workspace.send(date_fields).each do |col|
        defs.insert(i,{get_op_from_field(col).to_sym => get_container_from_field(col),
                        :condition => get_id_from_field(col).to_sym ,
                        :name => col.label , 
                        :container => get_container_from_field(col),     
                        :operator => get_op_from_field(col), 
                        :options => get_default_choices((col.field_type).to_sym), 
                        :value => "", 
                        :ff_name => col.name  
                      })
        i = i+ 1     
      end 
    defs
  end

  def get_op_list(name)
  	containers = Wf::Config.data_types[:itil_modules][name]
  	container_klass = Wf::Config.containers[containers.first].constantize
  	container_klass.operators.first   
  end

  def get_id_from_field(tf, mod = "#{cname}")
    if tf.column_name.nil?
      tf.name
    elsif tf.field_type == 'custom_lookup' || tf.global_field?
      "itil_#{mod}_additional_data.#{tf.column_name}"
    else
      "itil_#{mod}_cust_fields.#{tf.column_name}"
    end
  end

  def get_container_from_field(tf)
    container = tf.field_type.gsub('custom_', '').gsub(/^nested_field|lookup|default_category|lookup$/, 'dropdown')
    (container == "date") ? "time" : container
  end

  def maintenance_windows_list
    now = DateTime.now.utc
    windows = Account.current.change_windows.maintenance_windows.where({start_time: now.months_since(-2)..now.months_since(2)})
    return Change::ChangeWindowBlueprint.render_as_hash(windows, view: :private_api)
  end

  def get_default_choices(criteria_key, mod = "#{cname}", mod_constant = "Itil::#{cname.camelize}Constants")
    if criteria_key == :status
      status = Itil::Status.itil_status_names_from_cache(Account.current, mod)
      return status.map{|val| val.reverse}
    end
    
    return mod_constant.constantize.priorities_list_name.sort if criteria_key == :priority
    return Itil::ChangeTypeUtils.change_types_for_filter.sort if criteria_key == :change_type
    return mod_constant.constantize.impact_list_name.sort if criteria_key == :impact
    return mod_constant.constantize.risk_list_name.sort if criteria_key == :risk
    return mod_constant.constantize.release_type_list_name.sort if criteria_key == :release_type
    return mod_constant.constantize.known_error_list_name.sort if criteria_key == :known_error
    return mod_constant.constantize.approval_status_list_name.sort if criteria_key == :approval_status
    return fetch_responder_or_owner if criteria_key == :owner_id
    return fetch_groups if criteria_key == :group_id
    return fetch_requesters if criteria_key == :requester_id
    return maintenance_windows_list  if criteria_key == :change_window_id
    return TicketConstants.created_within_list if criteria_key == :created_at
    return CREATED_WITHIN_VALUES.map { |i| [i[2], I18n.t(i[1])] } if [:custom_date, :planned_start_date, :planned_end_date].include?(criteria_key)
    return fetch_departments if criteria_key == :department_id
    return fetch_workspaces(mod) if criteria_key == :workspace_id
    return []
  end
end
