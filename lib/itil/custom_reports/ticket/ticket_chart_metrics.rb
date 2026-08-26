module Itil::CustomReports::Ticket::TicketChartMetrics
  include Itil::CustomReports::Constants::ReportConstants
  include Itil::CustomReports::Constants::TicketConstants
  include Itil::CustomReports::Utils::LabelTransformer
  include TicketConstants

  #NOTE:- Group By includes (Custom Dropdown,Custom Date) ,
  #     Timeline includes (Custom Date), 
  #       Metrics such as SUM and AVG includes (Custom Number,Custom Decimal) 
  AGGREGATE = [:count,:sum,:avg]

  GROUP_BY = [:ticket_type,:priority,:impact,:urgency,:source,:status,:group_id,:agent_id,:department_id,
              :approval_status,:survey_result,:fr_escalated,:is_escalated,
              :first_response_status,:resolution_status,:req_location_id]

  PRIORITY_MATRIX_GROUP_BY = [:impact,:urgency] 

  METRIC = []

  TIME_LINE = [:created_at_date,:assigned_at_date,:resolved_at_date,:closed_at_date]

  COUNT_AGGR = [:ticket_id]

  SUM_AGGR = [:total_cost,:associated_ci_count]
  
  SR_ITEM_GROUP_BY = [:service_category,:service_item,:item_stage]
  
  SR_ITEM_AVG_AGGR = [:cost_per_request]
  
  SR_ITEM_SUM_AGGR = [:item_quantity,:cost_per_request]

  AVG_AGGR = [:total_cost,:first_resp_time_bhrs,:resolution_time_bhrs,:associated_ci_count]

  LABEL_MAP = {:aggregate => :aggregate_function, :group_by => :group_by,:metric => :metric,:time_line => :time_line,:aggregate_on => :aggregate_on}

  def ticket_chart_axes metric_hash, field_types =[]
    FIELD_TYPE.each do |k,v|
      fields = get_axes_fields(k,metric_hash)
      if @custom_map.present?
        fields.merge!(@custom_map[:c_group_by_list]) if k.eql?(:group_by) && @custom_map[:c_group_by_list].present?
        fields.merge!(@custom_map[:c_timeline_list]) if k.eql?(:time_line) && @custom_map[:c_timeline_list].present?
      end
      field_types.push({:field_type => v,:fields => structure_fields(fields)})
    end
    field_types
  end

  def get_axes_fields field_type,metric_hash
    fields = "Itil::CustomReports::Ticket::TicketChartMetrics::#{field_type.to_s.upcase}".constantize
    fields += SR_ITEM_GROUP_BY if field_type.eql?(:group_by) && service_request_display
    fields = format_with_label(fields,field_type)
    return fields unless field_type.eql?(:aggregate)
    # aggregate_set = fields.dup
    fields.delete_if do |metric_name, list|
      metric_hash[metric_name].first[:elements].empty?
    end
  end

  def ticket_chart_hash cust_fields
    metric_hash = get_metric_hash
    {
      :chart_type_hash  => CHART_TYPE_SYM_BY_ID,
      :field_type_hash  => FIELD_TYPE,
      :aggregates       => format_with_label(AGGREGATE,:aggregate),
      :attributes_for_groupby_option => get_group_by_options_list,
      :count_aggr       => metric_hash[:count],
      :sum_aggr         => metric_hash[:sum],
      :average_aggr     => metric_hash[:avg],
      :axes_hash        => ticket_chart_axes(metric_hash),
      :sr_item_fields   => (service_request_display ? SR_CHART_PROP.collect {|i| i[0] } : [])
    }
  end

  def get_metric_hash
    
    count_list = format_aggregate(COUNT_AGGR,:aggregate_on)
    if service_request_display
      sum_list   = format_with_label(SUM_AGGR + SR_ITEM_SUM_AGGR,:aggregate_on)
      avg_list   = format_with_label(AVG_AGGR + SR_ITEM_AVG_AGGR,:aggregate_on)
    else
      sum_list   = format_with_label(SUM_AGGR,:aggregate_on)
      avg_list   = format_with_label(AVG_AGGR,:aggregate_on)
    end
    if @custom_map.present? 
      if @custom_map[:c_metric_list].present?
        sum_list.merge!(@custom_map[:c_metric_list])
        avg_list.merge!(@custom_map[:c_metric_list])
      end 
    end
    {:count => count_list,:sum => structure_fields(sum_list), :avg => structure_fields(avg_list)}
  end

  def get_group_by_options_list
    options_list = group_by_options_list
    if @custom_map.present? and @custom_map[:c_group_by_options_hash].present? 
      options_list.merge!(@custom_map[:c_group_by_options_hash]) 
    end
    options_list
  end

  def format_with_label item_list,field_type, result_hash={}
    label_key = LABEL_MAP[field_type]
    if label_key.eql?(:group_by)
      item_list.each {|item| result_hash[item] = I18n.t("custom_reports.graph.tickets.#{label_key}.#{i18n_key_transform(item)}") }
    else
      item_list.each {|item| result_hash[item] = I18n.t("custom_reports.graph.tickets.#{label_key}.#{item}") }
    end
    result_hash
  end

  def format_aggregate item_list,field_type
    aggr = format_with_label(item_list,field_type)
    structure_fields(aggr)
  end

  def structure_fields aggr
    [{ :name  => "default_elements", :elements => scope_chart_fields(aggr)}]
  end

  def group_by_options_list result_set={}
    group_by_set = service_request_display ? (GROUP_BY + SR_ITEM_GROUP_BY) : GROUP_BY
    group_by_set.each do |grouping|
      result_set[grouping] = {
        :value   => I18n.t("custom_reports.graph.tickets.group_by.#{i18n_key_transform(grouping)}"), 
        :choices => default_groupby_list(grouping) 
      }
    end
    result_set
  end
  
  def default_groupby_list key
    case key
      when :ticket_type
         Account.current.ticket_types_from_cache.collect { |c| [c.id, c.value] }
      when :priority
        PRIORITIES.map { |i| [i[2],I18n.t(i[1])] }
      when :source
        Helpdesk::TicketSource.source_choices_by_id
      when :status
         Helpdesk::TicketStatus.status_names_from_cache(Account.current)
      when :group_id
        get_groups_from_cache
      when :agent_id
        get_agents_from_cache 
      when :department_id
        get_department_list(5)
      # when :req_location_id
      #   get_location_list(5)
      when :approval_status
        Itil::Approval::APPROVALS_STATUSES.map { |i| [i[2], Itil::Approval::translate_approval_name(i[1])] unless i[2].eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]) }.compact
      when :fr_escalated,:is_escalated 
        Itil::CustomReports::Constants::TicketConstants.escalated_options
      when :first_response_status,:resolution_status
        Itil::CustomReports::Constants::TicketConstants.sla_violated_options
      when :survey_result
        Survey.survey_names
      when :impact
        IMPACTS.map{|i| [i[2],I18n.t(i[1])] }
      when :urgency
        URGENCIES.map{|i| [i[2],I18n.t(i[1])] }
      when :service_category
        Account.current.catalog_categories.collect { |c| [c.id, c.name]}
      when :service_item
        Account.current.catalog_items.collect { |i| [ i.id, i.name]}
      when :item_stage
        Catalog::RequestedItem::REQUESTED_ITEM_STAGE.collect {|i| [i[2], I18n.t(i[1])]}
      when :req_location_id
        Account.current.cmdb_locations.collect {|i| [i.id,i.name]}
    end
  end
end