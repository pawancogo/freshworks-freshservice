class Itil::CustomReports::Ticket::TicketReportProperties < Itil::CustomReports::ReportProperties

  include Itil::CustomReports::Constants::TicketConstants
  include Itil::CustomReports::Ticket::TicketChartMetrics
  include Itil::CustomReports::Ticket::PropertiesHelper

  attr_reader :custom_map,:agent_scope,:feature_matrix,:scoped_table_fields,:service_request_display

  DEFAULT_DATES = [
    [ :created_at_date,   "custom_reports.ticket.filter.created_at_date",  :general_created_at],
    [ :assigned_at_date,  "custom_reports.ticket.filter.assigned_at_date", :general_assingned_at],
    [ :resolved_at_date,  "custom_reports.ticket.filter.resolved_at_date", :general_resolved_at],
    [ :closed_at_date,    "custom_reports.ticket.filter.closed_at_date",   :general_closed_at]
  ]

  ADDITIONAL_DATES = []  

  def initialize
    @module_type    = MODULE_NAME_BY_KEY[1]
    @custom_fields  = Account.current.ticket_fields.custom_fields 
    @custom_fields << Account.current.ticket_fields.category_field if Account.current.features_included?(:default_category)
    @agent_scope    = User.current.agent.find_ticket_scope
    @feature_matrix = init_feature_matrix
  end

  def init_feature_matrix
    f_hash = {} 
    [:itil_modules,:priority_matrix,:service_catalog,:cmdb].each do |f_name|
      f_hash[f_name] = feature_present?(f_name)
    end
    f_hash
  end

  def feature_present? feature_name
    if feature_name.eql?(:priority_matrix)
      Account.current.features_included?(feature_name) && Account.current.urgency_impact_present?
    else
      Account.current.features_included?(feature_name)
    end
  end

  def fetch_service_item_property_hash
    label_upcase = @serv_item.name.upcase
    c_group_by_options_hash = {}
    
    field_arr = []
    group_by_arr = []
    c_group_by_hash = {:name => @serv_item.name, :label => label_upcase,:elements => {}}
    c_timeline_hash = {:name => @serv_item.name, :label => label_upcase,:elements => {}}
    c_metric_hash = {:name => @serv_item.name, :label => label_upcase,:elements => {}}
    
    @required_service_item_fields.each do |field|
      fieldtype       =  field.field_type.to_sym
      field_arr       << field_format(field).merge!(:sr_item_id => field.item_id) if ALLOWED_COLUMNS_FIELD_TYPE.include?(fieldtype)
        
        if ALLOWED_GROUPBY_FIELD_TYPE.include?(fieldtype)
            group_by_arr    << field_format(field).merge!(:sr_item_id => field.item_id) 
            c_group_by_hash[:elements][field.name.to_sym] = field.label if !fieldtype.eql?(:custom_date)
            if [:custom_dropdown,:custom_checkbox].include?(fieldtype)
              c_group_by_options_hash[field.name.to_sym] = {
                        :value => field.label,
                        :choices => chart_group_options_hash(field)
              }
            end 
        end

        c_metric_hash[:elements][field.name.to_sym] = field.label  if ALLOWED_CHART_METRIC_FIELD_TYPE.include?(fieldtype)
        c_timeline_hash[:elements][field.name.to_sym] = field.label if fieldtype.eql?(:custom_date)
    end

    field_arr.insert(0,{:name => -1,:label => label_upcase, :sr_item_id => @serv_item.id}) if field_arr.present?
    group_by_arr.insert(0,{:name => -1,:label => label_upcase, :sr_item_id => @serv_item.id}) if group_by_arr.present?

    {:field_list      => field_arr,     :group_by_list   => group_by_arr, :c_group_by_list => c_group_by_hash,
     :c_metric_list=> c_metric_hash,    :c_timeline_list => c_timeline_hash, :c_group_by_options_hash => c_group_by_options_hash}
  end

  def fetch_service_item_report_metrics args = {} 
    @service_request_display = Account.current.features_included?(:service_catalog) 
    if args[:other_properties]
      @custom_map = loop_in_custom_fields
      @scoped_table_fields = get_scoped_table_fields
      fetch_fields
      fetch_chart_metrics
      fetch_group_by_list
    end
    #Append Item Custom Fields to Chart and Table section
    if args[:operator] == "is" && @service_request_display 
      @serv_item = Account.current.catalog_items.find_by(id: args[:item_id].to_i)
      @required_service_item_fields = @serv_item.catalog_item_fields.visible.all.includes([:picklist_values,:nested_fields]).order(:position) if @serv_item
      return unless @required_service_item_fields
      si_property_hash = fetch_service_item_property_hash
      @field_data    += si_property_hash[:field_list]
      @group_by_list += si_property_hash[:group_by_list]
      @chart_data[:sum_aggr]     << si_property_hash[:c_metric_list]
      @chart_data[:average_aggr] << si_property_hash[:c_metric_list]
      @chart_data[:sr_item_fields] |= @required_service_item_fields.collect {|i| i[:name]} 
      @chart_data[:attributes_for_groupby_option].merge!(si_property_hash[:c_group_by_options_hash])
      @chart_data[:axes_hash].each do |axes|
          axes[:fields] << si_property_hash[:c_group_by_list]  if axes[:field_type].eql?(2)
          axes[:fields] << si_property_hash[:c_timeline_list]  if axes[:field_type].eql?(4)
      end
    end
  end


  def fetch_properties args={}
    @service_request_display = (args[:ticket_type_id] == Account.current.ticket_types_from_cache.find{|i| i[:value].eql?('Service Request')}.try(:id) && 
                        Account.current.features_included?(:service_catalog))
    @custom_map = loop_in_custom_fields
    @scoped_table_fields = get_scoped_table_fields
    super(args)
    fetch_service_item_report_metrics(args) if args[:item_id] && args[:operator] == "is" #service item filter edit case
  end

  def ticket_filters
    filter_set = incidents_filter + serivice_request_filter + redshift_filter 
    filter_set += service_catalog_filter if @service_request_display
    @ticket_type_filter  = ticket_type_filter
    scope_filters(filter_set)
  end
  
  def ticket_type_filter
    [{ :name => "ticket_type",       :value => I18n.t('custom_reports.ticket.filter.ticket_type'),      :domtype => "dropdown",                 :choices => fetch_filter_choices(:ticket_type),        :operatortype => "only_is",        :fieldtype => "def_ticket_type"}]
  end

  def incidents_filter
   [
      { :name => -2,                  :value => I18n.t('click_to_select_filter') },
      { :name => "priority",          :value => I18n.t('custom_reports.ticket.filter.priority'),         :domtype => "custom_select",            :choices => fetch_filter_choices(:priority),           :operatortype => "multi_select",   :fieldtype => "def_priority"},
      { :name => "impact",            :value => I18n.t('custom_reports.ticket.filter.impact'),           :domtype => "custom_select",            :choices => fetch_filter_choices(:impact),             :operatortype => "multi_select",   :fieldtype => "def_impact"},
      { :name => "urgency",           :value => I18n.t('custom_reports.ticket.filter.urgency'),          :domtype => "custom_select",            :choices => fetch_filter_choices(:urgency),            :operatortype => "multi_select",   :fieldtype => "def_priority"},
      { :name => "source",            :value => I18n.t('custom_reports.ticket.filter.source'),           :domtype => "custom_select",            :choices => fetch_filter_choices(:source),             :operatortype => "multi_select",   :fieldtype => "def_source"},
      { :name => "status",            :value => I18n.t('custom_reports.ticket.filter.status'),           :domtype => "custom_select",            :choices => fetch_filter_choices(:status),             :operatortype => "multi_select",   :fieldtype => "def_status"},
      { :name => "group_id",          :value => I18n.t('custom_reports.ticket.filter.group_id'),          :domtype => "custom_select",            :choices => fetch_filter_choices(:group),              :operatortype => "multi_select",   :fieldtype => "def_group"},
      department_hash,
      { :name => "requester_id",      :value => I18n.t("custom_reports.ticket.filter.#{i18n_key_transform('requester_id')}"),      :domtype => "autocomplete_dropdown",    :choices => nil,                                       :operatortype => "multi_select",   :fieldtype => "def_requester",  :url => "/search/autocomplete/requesters"},    
      { :name => "agent_id",          :value => I18n.t('custom_reports.ticket.filter.agent_id'),          :domtype => "custom_select",            :choices => fetch_filter_choices(:agent),              :operatortype => "multi_select",   :fieldtype => "def_agent"},    
      { :name => "approval_status",   :value => I18n.t('custom_reports.ticket.filter.approval_status'),   :domtype => "custom_select",            :choices => fetch_filter_choices(:approval_status),    :operatortype => "multi_select",  :fieldtype =>  "def_approval_status"},
      { :name => "survey_result",     :value => I18n.t('custom_reports.ticket.filter.survey_result'),     :domtype => "custom_select",            :choices => fetch_filter_choices(:survey_result),      :operatortype => "multi_select",  :fieldtype =>  "def_survey_result"},
      { :name => "req_location_id",   :value => I18n.t("custom_reports.ticket.filter.#{i18n_key_transform('req_location_id')}"),:domtype => "one_time_ajax",          :choices => nil,    :operatortype => "multi_select",         :fieldtype => "default_req_location_id"  , :url => "/itil/custom_reports/ticket/fetch_option_list" },
      { :name => "due_by_time",                 :value => I18n.t('custom_reports.ticket.filter.due_by_time'),                   :domtype => "timer_calendar_combo",   :choices => nil,    :operatortype => "timer_calendar_combo", :fieldtype => "def_due_by", :timer_options => timer_options_list, :default_date_range => max_filter_date_range},
      { :name => "first_resp_time_bhrs",        :value => I18n.t('custom_reports.ticket.filter.first_resp_time_bhrs'),          :domtype => "timer_text_input",       :choices => nil,    :operatortype => "timer_types",          :fieldtype => "def_first_resp_time_by_bhrs",   :timer_options => timer_options_list},
      { :name => "resolution_time_bhrs",        :value => I18n.t('custom_reports.ticket.filter.resolution_time_bhrs'),          :domtype => "timer_text_input",       :choices => nil,    :operatortype => "timer_types",          :fieldtype => "def_time_to_resolution_in_bhrs",:timer_options => timer_options_list},
      { :name => "avg_response_time",           :value => I18n.t('custom_reports.ticket.filter.avg_response_time'),             :domtype => "timer_text_input",       :choices => nil,    :operatortype => "timer_types",          :fieldtype => "def_avg_response_time_hrs",     :timer_options => timer_options_list},
      { :name => "ticket_age",                  :value => I18n.t('custom_reports.ticket.filter.ticket_age'),                    :domtype => "timer_text_input",       :choices => nil,    :operatortype => "timer_types",          :fieldtype => "virtual_ticket_age",            :timer_options => timer_options_list},
      { :name => "elapsed_time",                :value => I18n.t('custom_reports.ticket.filter.elapsed_time'),                  :domtype => "timer_text_input",       :choices => nil,    :operatortype => "timer_types",          :fieldtype => "virtual_elapsed_time",          :timer_options => timer_options_list}
    ] 
  end

  def serivice_request_filter
    [
      { :name => "requested_for",     :value => I18n.t('custom_reports.ticket.filter.requested_for'),        :domtype => "autocomplete_dropdown",        :choices => nil,     :operatortype => "multi_select",  :fieldtype => "sr_requested_for",  :url => "/search/autocomplete/requesters"},
      { :name => "total_cost",        :value => I18n.t('custom_reports.ticket.filter.total_cost'),           :domtype => "number",                       :choices => nil,     :operatortype => "comparison",    :fieldtype => "sr_total_cost"},   
      { :name => "total_qty_requested",:value => I18n.t('custom_reports.ticket.filter.total_qty_requested'), :domtype => "number",                      :choices => nil,     :operatortype => "comparison",    :fieldtype => "sr_total_qty"}
    ]
  end
  
  def service_catalog_filter
    [
      { :name => "service_category", :value => I18n.t('custom_reports.ticket.filter.service_category'), :domtype => "custom_select", :choices => fetch_filter_choices(:service_category), :operatortype => "multi_select", :fieldtype => "sr_service_category"},
      { :name => "service_item", :value => I18n.t('custom_reports.ticket.filter.service_item'), :domtype => "multiple_select_subconditions", :choices => fetch_filter_choices(:service_item), :operatortype => "multi_select", :fieldtype => "sr_service_item"},
      { :name => "item_stage", :value => I18n.t('custom_reports.ticket.filter.item_stage'), :domtype => "custom_select", :choices=> fetch_filter_choices(:item_stage),:operatortype => "multi_select", :fieldtype => "sr_item_stage"}
    ]
  end


  def redshift_filter
    [
      { :name => "group_reassigned_count",  :value => I18n.t('custom_reports.ticket.filter.group_reassigned_count'), :domtype => "number",                :choices => nil,                                    :operatortype => "comparison",    :fieldtype => "rs_group_reassigned_count"},
      { :name => "reopened_count",          :value => I18n.t('custom_reports.ticket.filter.reopened_count'),         :domtype => "number",                :choices => nil,                                    :operatortype => "comparison",    :fieldtype => "rs_reopened_count"},
      { :name => "associated_ci_count",     :value => I18n.t('custom_reports.ticket.filter.associated_ci_count'),    :domtype => "number",                :choices => nil,                                    :operatortype => "comparison",    :fieldtype => "rs_associated_ci_count"},
      { :name => "child_tickets_count",     :value => I18n.t('custom_reports.ticket.filter.child_tickets_count'),    :domtype => "number",                :choices => nil,                                    :operatortype => "comparison",    :fieldtype => "rs_child_tickets_count"},
      { :name => "task_count",              :value => I18n.t('custom_reports.ticket.filter.task_count'),             :domtype => "number",                :choices => nil,                                    :operatortype => "comparison",    :fieldtype => "rs_task_count"},
      { :name => "fr_escalated",            :value => I18n.t('custom_reports.ticket.filter.fr_escalated'),           :domtype => "dropdown",              :choices => fetch_filter_choices(:fr_escalated),    :operatortype => "only_is",       :fieldtype => "rs_fr_escalated"},
      { :name => "is_escalated",            :value => I18n.t('custom_reports.ticket.filter.is_escalated'),           :domtype => "dropdown",              :choices => fetch_filter_choices(:is_escalated),    :operatortype => "only_is",       :fieldtype => "rs_is_escalated"},
      { :name => "first_response_status",   :value => I18n.t('custom_reports.ticket.filter.first_response_status'),  :domtype => "dropdown",              :choices => fetch_filter_choices(:first_response_status),:operatortype => "only_is",      :fieldtype => "rs_first_resp_status"},
      { :name => "resolution_status",       :value => I18n.t('custom_reports.ticket.filter.resolution_status'),      :domtype => "dropdown",              :choices => fetch_filter_choices(:resolution_status),    :operatortype => "only_is",      :fieldtype => "rs_resolution_status"},
      # { :name => "req_location_id",         :value => I18n.t("custom_reports.ticket.filter.#{i18n_key_transform('req_location_id')}"),        :domtype => "one_time_ajax",         :choices => nil,                                    :operatortype => "multi_select",  :fieldtype => "rs_req_location_id",       :url => "/itil/custom_reports/ticket/fetch_option_list" },
      { :name => "agent_reassigned_count",  :value => I18n.t('custom_reports.ticket.filter.agent_reassigned_count'), :domtype => "number",                :choices => nil,                                    :operatortype => "comparison",    :fieldtype => "rs_agent_reassigned_count"},
    ]
  end

  def department_hash  
    if feature_present? :department_search
      { :name => "department_id",     :value => I18n.t("custom_reports.ticket.filter.#{i18n_key_transform('department_id')}"),     :domtype => "autocomplete_dropdown",    :choices => nil,                                       :operatortype => "multi_select",   :fieldtype => "def_department", :url => "/search/autocomplete/departments" } 
    else
      { :name => "department_id",     :value => I18n.t("custom_reports.ticket.filter.#{i18n_key_transform('department_id')}"),     :domtype => "one_time_ajax",            :choices => nil,                                       :operatortype => "multi_select",   :fieldtype => "def_department", :url => "/itil/custom_reports/ticket/fetch_option_list" } 
    end
  end

  def filter_choices field 
    special_case = [['-1', I18n.t('none')]]
    case field.field_type.to_sym
      when :nested_field
        field.nested_choices_for_reports([['', I18n.t('none')]])
      when :custom_dropdown
        special_case + field.picklist_values.collect { |c| [c.id, c.value ] }
      when :custom_date 
        populate_date_choices(default_date_choice)  
      when :default_category 
        field.nested_choices_for_reports([['', I18n.t('none')]])
    end
  end

  def nested_child_format field,add_colname=true
    format = { :name => field.name, :label => field.label}
    format[:column_name] = field.flexifield_def_entry.flexifield_name if add_colname
    format
  end

  def fetch_fields
    @field_data = format_add_fields(ALLOWED_COLUMNS_FIELD_TYPE) + @custom_map[:field_list]
    @field_data.each{|field| field[:selected] = true if PRE_SELECTED_FIELDS.include?(field[:name]) }
  end

  def format_add_fields allowed_fields,field_arr=[]
    scoped_table_fields.each do |prop|
            field_arr << ({
            :name       => prop[0],
            :label      => I18n.t("custom_reports.ticket.field.#{i18n_key_transform(prop[0])}"),
            :field_type => prop[3]
            }) if allowed_fields.include?prop[4]
    end
    field_arr
  end

  def fetch_group_by_list field_arr=[]
    field_arr << {:name => "" , :label => I18n.t('none')} 
    @group_by_list = field_arr + format_add_fields(ALLOWED_GROUPBY_FIELD_TYPE) + @custom_map[:group_by_list]
  end

  def loop_in_custom_fields field_arr=[], group_by_arr=[], c_group_by_hash={}, c_metric_hash={},c_timeline_hash={}, c_group_by_options_hash={}
    @custom_fields.each do |field|
      fieldtype       =  field.field_type.to_sym
      field_arr       << field_format(field) if ALLOWED_COLUMNS_FIELD_TYPE.include?(fieldtype)
        
        if ALLOWED_GROUPBY_FIELD_TYPE.include?(fieldtype)
            group_by_arr    << field_format(field) 
            c_group_by_hash[field.name.to_sym] = field.label if !fieldtype.eql?(:custom_date)
            if [:custom_dropdown,:custom_checkbox].include?(fieldtype)
              c_group_by_options_hash[field.name.to_sym] = {
                        :value => field.label,
                        :choices => chart_group_options_hash(field)
              }
            end 
        end

        c_metric_hash[field.name.to_sym] = field.label  if ALLOWED_CHART_METRIC_FIELD_TYPE.include?(fieldtype)
        c_timeline_hash[field.name.to_sym] = field.label if fieldtype.eql?(:custom_date)
    end
    {:field_list      => field_arr,     :group_by_list   => group_by_arr, :c_group_by_list => c_group_by_hash,
     :c_metric_list=> c_metric_hash,    :c_timeline_list => c_timeline_hash, :c_group_by_options_hash => c_group_by_options_hash}
  end
 
  def field_format field
    {
      :name          => field.name,
      :label         => field.label,
      :field_type    => field.field_type,
      :nested_fields => Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) ? ticket_nested_fields(field) :  []
    }
  end

  def ticket_nested_fields field, nf_arr = []
    all_fields = field.respond_to?(:nested_ticket_fields) ? field.nested_ticket_fields : field.nested_fields
    all_fields.each {|n_field| nf_arr << nested_child_format(n_field,false)}
    nf_arr
  end

  def chart_group_options_hash field
    list = fetch_filter_choices(field.field_type.to_sym,field) || []
    list.insert(0,[-1, I18n.t('none')])
  end

  #Start of scope related methods
  
  #Input : Array of Hash
  def scope_filters filter_set
    filter_set.delete_if do |f|
      flag = false
      next unless f[:name].is_a?(String)
      f_name = f[:name].to_sym 
      if FEATURED_FIELDS[f_name].present? 
        feature_name = FEATURED_FIELDS[f_name]
        flag = !feature_matrix[feature_name]
      elsif f_name.eql?(:agent_id) and agent_scope.eql?(:assigned_tickets) 
        flag = true
      end
      flag
    end
    filter_set
  end

  #Input : Nested Array
  def get_scoped_table_fields
    new_prop_map = TICKET_PROP_MAP.dup + USER_PROP_MAP.dup 
    new_prop_map = new_prop_map  + SR_ITEM_PROP_MAP.dup + C_ITEM_PROP_MAP.dup if service_request_display
    new_prop_map.delete_if do |prop|
      field_name = prop[0].to_sym
      flag = false
      if FEATURED_FIELDS[field_name].present? 
        feature_name = FEATURED_FIELDS[field_name]
        flag = !feature_matrix[feature_name]
      end
      flag
    end
    new_prop_map
  end

  #Input : Hash
  def scope_chart_fields f_hash
    f_hash.delete_if do |k,v|
      flag = false
      f_name = k.to_sym
      if FEATURED_FIELDS[f_name].present? 
        feature_name = FEATURED_FIELDS[f_name]
        flag = !feature_matrix[feature_name]
      elsif f_name.eql?(:agent_id) and agent_scope.eql?(:assigned_tickets) 
        flag = true
      end
      flag
    end
  end

  #End of scope related methods

end 