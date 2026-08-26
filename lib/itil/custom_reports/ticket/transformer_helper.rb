module Itil::CustomReports::Ticket::TransformerHelper

  include Itil::CustomReports::Constants::TicketConstants
  include Itil::CustomReports::Constants::ReportConstants

  def validate_filters passed=true
    validate_scope
    determine_join_state #Added for Service Request Reports
    ticket_type = filter_hash.find{|i| i[:name] == "ticket_type" }
    if ticket_type
      type_hash = Account.current.ticket_types_from_cache.collect { |c| [c.value,c.id] }.to_h
      if ticket_type[:value].to_i.eql?(type_hash["Incident"]) 
        filter_hash.each do |filter| 
          filter_name = filter[:name].to_sym
          passed = false if SR_FILTERS.has_key?(filter_name)
        end
      end
    end
    passed
  end

  def determine_join_state
    ritem_field_present = false
    creport    = @query_param[:request_params][:report_object]
    @query_param[:request_params].delete(:report_object)
    chart_data = creport ? creport.chart_metrics : []
    table_data = if @query_param[:report_action].include?(:chart)
                    creport.attributes_list[:attr_list]
                 else
                    tab_data = field_hash.dup 
                    table_group_by.present? ? tab_data << table_group_by : tab_data
                 end
    chart_data.each do |chart_field|
      if chart_field
        chart_field.each do |key,value|
          next if key.to_sym.eql?(:chart_type)
          ritem_field_present = true if SR_CHART_NATIVE_FIELDS_BY_ETL_FIELDS.key?(value[:field_name].to_sym)
        end
      end
    end
    #If not present in chart, check for table
    ritem_field_present = table_has_item_fields?(table_data) unless ritem_field_present
    @query_param[:request_params][:ritem_field_present] = ritem_field_present  
  end

  def table_has_item_fields?(table_data)
    table_data.each do |field|
      return true if field.key?(:sr_item_id) || SR_FIELDS_TYPE.include?(field[:field_type])
    end 
    return false
  end

  def validate_scope
    etl_hits[:filter_cols] = []
    etl_hits[:sr_filter_cols] = []
    agent_scope = User.current.agent.find_ticket_scope
    scoper_hash = {}
    scoper_hash[:agent_scope] =  agent_scope
    scoper_hash[:current_user_id] = User.current.id
    if agent_scope.eql?(:group_tickets)
      scoped_group_ids = get_scoped_group_ids
      scoper_hash[:scoped_group_ids] = scoped_group_ids.uniq
      etl_hits[:filter_cols] += [:group_id,:agent_id]
    elsif agent_scope.eql?(:assigned_tickets)
      etl_hits[:filter_cols] << :agent_id
    elsif agent_scope == :all_tickets
      if Account.current.secret_groups_enabled?
        scoper_hash[:restricted_groups_enabled] = true
        unaccessible_group_ids = User.current.unaccessible_group_ids_to_user
        unaccessible_group_ids.insert(0, 0) if unaccessible_group_ids.blank?
        scoper_hash[:unaccessible_group_ids] = unaccessible_group_ids
      else
        scoper_hash[:restricted_groups_enabled] = false
      end
    end
    query_param[:request_params][:ticket_scoper] = scoper_hash 
  end

  def eval_and_transform_agent_filter(agent_filter) #validate agent identity
    active_agents = Account.current.agents_from_cache.collect {|i| i.user_id}
    if agent_filter[:value].is_a?(Array) #for operators [includes, does_not_include]
      agent_filter[:value].select! { |id| id.eql?("-1") || active_agents.include?(id.to_i)}
      agent_filter[:value].push("-1") if agent_filter[:value].blank?
      agent_filter[:value] = agent_filter[:value].to_s if agent_filter[:value].size == 1
    else #for operators [is,is_not ]
      agent_filter[:value] = "-1" unless active_agents.include?(agent_filter[:value].to_i)
    end
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def transform_service_request_items_filter(c_filter, item_id = nil)
    return unless c_filter 
    cf_name = c_filter[:name].to_sym
    if sr_filter_map.has_key?(cf_name) #default fields
      etl_col_name = sr_filter_map[cf_name]
      c_filter[:name] = etl_col_name  
      etl_hits[:sr_filter_cols] << etl_col_name
    else #custom fields
      sr_custom_filter_list = item_id ? sr_custom_fields.where("item_id=?", item_id) : sr_custom_fields
      c_field_obj = sr_custom_filter_list.detect { |i| i.field_type == c_filter[:fieldtype] && i[:name] == c_filter[:name] }
      if c_field_obj
        case c_filter[:fieldtype].to_sym
        when :nested_field
          c_filter[:value] = ""  if c_filter[:value].eql?("0")
          c_filter[:nested_rules].each do |nf|    
            nf[:name] = nf[:column_name]
            nf[:value] = "" if nf[:value].eql?("0")
            etl_hits[:sr_filter_cols] << nf[:name]
          end        
        when :custom_date
          date_hash = fetch_date_range(c_filter)
          c_filter[:start_date] = date_hash[:start_date]
          c_filter[:end_date]   = date_hash[:end_date]
        end
        c_filter[:name] = c_field_obj.column_name
        etl_hits[:sr_filter_cols] << c_field_obj.column_name    
      end
    end

    if c_filter.has_key?(:subconditions) #iterate for service item subconditions
      sub_condts = c_filter[:subconditions]
      if sub_condts
        sub_condts.each do |item_id,item_filters|
          item_filters.each do |sub_filter|
            transform_service_request_items_filter(sub_filter, item_id)
          end
        end
      end #end if sub condition filters
    end #end if subconditions     
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def transform_filter
    remove_default_date_filter
    remove_default_ticket_type_filter
    filter_hash.each do |c_filter|
      c_filter.symbolize_keys! unless c_filter.is_a?(HashWithIndifferentAccess)
      cf_name = c_filter[:name].to_sym
      if default_filter_map.has_key?(cf_name)
        etl_col_name = default_filter_map[cf_name]
        c_filter[:name] = etl_col_name
        etl_hits[:filter_cols] << etl_col_name
        eval_and_transform_agent_filter(c_filter) if cf_name.eql?(:agent_id)
        transform_time_filter(c_filter,etl_col_name) if default_date_filters.include?(cf_name)
      elsif sr_filter_map.has_key?(cf_name) #service request item filters
        item_id = c_filter[:value] if cf_name.eql?(:service_item) && !c_filter[:value].eql?("0")
        transform_service_request_items_filter(c_filter, item_id)
        etl_hits[:sr_filter_cols].uniq!
      elsif dimension_data[:user_filter_map].key?(cf_name)
        c_filter[:name] = dimension_data[:user_filter_map][cf_name]
        dimension_data[:filters][:user] << c_filter
      else #Custom Fields
        field_obj= custom_fields.detect{|i| i.field_type == c_filter[:fieldtype] && i.name==c_filter[:name]}
        if field_obj
          case c_filter[:fieldtype].to_sym
            when :nested_field, :default_category   
              nested_set = field_obj.nested_ticket_fields
              c_filter[:value] = ""  if c_filter[:value].eql?("0")
              c_filter[:nested_rules].each do |nf|    
                nf[:name] = nf[:column_name] 
                nf[:value] = "" if nf[:value].eql?("0")
                etl_hits[:filter_cols] << nf[:name]
              end        
            when :custom_date
              date_hash = fetch_date_range(c_filter)
              c_filter[:start_date] = date_hash[:start_date]
              c_filter[:end_date]   = date_hash[:end_date]
          end
          # Custom check box case is handled here
          etl_col_name = category_field?(field_obj) ? c_filter[:name] : field_obj.flexifield_def_entry.flexifield_name
          c_filter[:name] = etl_col_name # To change name only after value is changed
          etl_hits[:filter_cols] << etl_col_name
        end 
      end
    end
    # @etl_hits[:filter_cols] = etl_hits[:filter_cols]
    query_param[:request_params][:dim_filters] =  dimension_data[:filters]
  end


  def add_group_by_to_field_hash
    if table_group_by.key?(:sr_item_id) && !field_hash.find {|i| i[:name] == table_group_by[:name] && i[:sr_item_id] == table_group_by[:sr_item_id]}.present?
      field_hash << table_group_by
    elsif !field_hash.find{|i| i[:name] == table_group_by[:name]}.present?
      field_hash << table_group_by
    end
  end


  def init_dimension_data
    dimension_data[:filters] = {}
    query_param[:request_params][:dim_filters] = {}
    TICKET_DIMENSIONS.each do |model|
      dimension_data["#{model}_filter_map".to_sym] = eval("#{model.upcase}_FILTER_TO_ETL_MAPPING")
      dimension_data["#{model}_field_map".to_sym]  = eval("#{model.upcase}_NATIVE_FIELDS_BY_ETL_FIELDS")
      dimension_data[:filters]["#{model}".to_sym]  = []
    end
  end

  def transform_group_by_field(collection,collection_etl_key,etl_col_name = nil)
    grouping_by = table_group_by[:name]
    table_group_by[:actual_name] = grouping_by
    etl_col_name = collection[grouping_by.to_sym] if etl_col_name.blank? 
    table_group_by[:name] = etl_col_name
    @etl_hits[collection_etl_key] = etl_col_name
  end
  
  def transform_table_group_by
    group_by_name = table_group_by[:name]
    group_by_sym  = group_by_name.to_sym
    add_group_by_to_field_hash
    if default_field_map.include?(group_by_sym)
        transform_group_by_field(default_fields,:t_group_by_cols)
    elsif dimension_data[:user_field_map].key?(group_by_sym)
        transform_group_by_field(dimension_data[:user_field_map],:user_t_group_by_cols)
    elsif @sr_default_fields.key?(group_by_sym)
        transform_group_by_field(@sr_default_fields,:sr_t_group_by_cols)
    elsif table_group_by.key?(:sr_item_id) && (req_field = @sr_custom_fields.detect{|i| i.name == group_by_name}).present? #Custom Fields
        etl_col_name = req_field.column_name
        transform_group_by_field({},:sr_t_group_by_cols,etl_col_name)
    elsif (req_field = custom_fields.detect{|i| i.name == group_by_name}).present?
        etl_col_name = req_field.flexifield_def_entry.flexifield_name
        transform_group_by_field({},:t_group_by_cols,etl_col_name)
    end
  end

  def transform_time_filter filter, etl_col_name
    name = filter[:name].to_sym
    if filter[:timer_type].present? && !name.eql?(:due_by_time)
      if is_virtual_filter?(name)
        etl_hits[:filter_cols] << VIRTUAL_FILTER_START_DATE[name] #Added to fetch in latest_fact 
        filter[:value] = minute_conversion(filter)
      else 
        filter[:value] = seconds_conversion(filter)
      end
    else
        date_hash = fetch_date_range(filter)   
        filter[:start_date] = date_hash[:start_date]
        filter[:end_date]   = date_hash[:end_date]
    end
  end

  def seconds_conversion filter
     formula = TIMER_TYPES_ID_BY_FORMULA[filter[:timer_type].to_i]
     eval("#{filter[:value]}.#{formula}.seconds")
  end

  def minute_conversion filter
    formula = TIMER_TYPES_ID_BY_FORMULA[filter[:timer_type].to_i]
    case formula
      when :minute 
        return filter[:value].to_i
      when :hour
        return filter[:value].to_i * 60
      when :day 
        return filter[:value].to_i * 24 * 60
    end
  end

  def is_virtual_filter? filter_name
    [:elapsed_time,:ticket_age].include?(filter_name)
  end

  def get_scoped_group_ids
    @scoped_group_ids ||= User.current.privileged_groups(:manage_tickets)
  end

  def remove_default_date_filter
    default_date_filter = filter_hash.find{|i| i[:fieldtype] == "default_report_date"}
    if [:resolved_at_date,:closed_at_date].exclude?(default_date_filter[:name].to_sym)
      filter_hash.delete(default_date_filter) 
    end
  end

  def remove_default_ticket_type_filter
    ticket_type_filter = filter_hash.find {|i| i[:fieldtype] == "def_ticket_type" }
    ticket_type_filter ||= DEFAULT_TICKET_TYPE_FILTER
    query_param[:request_params][:ticket_type_filter] = ticket_type_filter
    supported_ticket_types = Account.current.ticket_types_from_cache
    query_param[:request_params][:ticket_types] = supported_ticket_types.collect {|types| [types.id,types.value] }
    query_param[:sub_module_type] = "service_catalog" if ticket_type_filter[:value].to_i == supported_ticket_types.find{|i| i[:value].eql?('Service Request')}.try(:id)
    filter_hash.delete(ticket_type_filter)
  end

end