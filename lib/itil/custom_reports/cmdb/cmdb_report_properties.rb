class Itil::CustomReports::Cmdb::CmdbReportProperties < Itil::CustomReports::ReportProperties

  include Itil::CustomReports::Cmdb::PropertiesHelper
  include Itil::CustomReports::Constants::CmdbConstants
  include Itil::CustomReports::Cmdb::CmdbChartMetrics
  include Cmdb::CmdbConstants
  include Asset::CiTypeToAssetType
  include Itil::CustomReports::Utils::LabelTransformer

  attr_accessor :ci_type_filter,:ci_types

  DEFAULT_DATES = [
          [ :created_at, "custom_reports.cmdb.filter.filter_date.created_at", :general_created_at]
    ]
  ADDITIONAL_DATES = []  

  def initialize
    @ci_types      = Account.current.ci_types.select("id,name,label,ancestry,ref_id")
    #vel -  this can be instantiated when calling ci_type_property_set ajax call - DONE
    #vel -  fetch only requested ci_type id & its parent custom fields - DONE 
    super({:module_type => "cmdb"})
  end

  def fetch_properties args
    super(args)
    ci_type_id = args[:ci_type_id].to_i
    add_level_in_core_properties(ci_type_id) if add_level_prop?(ci_type_id)
    if ci_type_id && ci_type_id != 0
      self_n_parent_ids = get_ci_and_ancestry_ids(ci_type_id)
      alter_ci_type_options(ci_type_id) 
      @required_ci_type_fields = Account.current.ci_type_fields.visible.where(ci_type_id: self_n_parent_ids).includes([:nested_fields,:picklist_values]).order('table_name', 'label').group_by(&:ci_type_id)
      property_hash   = fetch_property_hash
      @filter_data   += property_hash[:filter_list]
      @date_filter   += property_hash[:date_filter_list]
      @field_data    += property_hash[:field_list]
      @group_by_list += property_hash[:group_by_list]
      @chart_data     = add_ci_type_chart_properties(property_hash[:chart_list])
    end
    alter_ci_default_date_choices
  end

  def add_level_prop? ci_type_id,path_ref_ids =[]
    return true if ci_type_id == 0
    ci_type_obj = ci_types.find{|i| i.id == ci_type_id}
    if ci_type_obj.present?
        self_n_parent_ids = get_ci_and_ancestry_ids(ci_type_id)
        self_n_parent_ids.each do |m|
            ci_type = ci_types.find{|n| n.id == m}
            return true if ci_type && (LEVEL_IN_CORE_REF_ID.include? CI_TYPES_ID_VS_LABEL[ci_type.ref_id])
        end
    end
    return false
  end

  def add_level_in_core_properties ci_type_id
      @filter_data   += level_in_core_filters
      @field_data    += general_prop_fields(LEVEL_IN_CORE_MAP)
      @group_by_list += general_group_by_fields(LEVEL_IN_CORE_MAP)
      add_level_in_core_chart_fields
  end
 
  def add_ci_type_chart_properties args
    @chart_data[:axes_hash].each do |axes|
        axes[:fields] += args[:c_group_by_arr]  if axes[:field_type].eql?(2)
        axes[:fields] += args[:c_timeline_arr]  if axes[:field_type].eql?(4)
    end
    @chart_data[:sum_aggr]     += args[:c_metric_arr]
    @chart_data[:average_aggr] += args[:c_metric_arr]
    @chart_data[:attributes_for_groupby_option].merge!(args[:c_group_by_options_hash])
    @chart_data
  end

  def alter_ci_type_options ci_type_id,ci_children=[]
     ci_type_obj = ci_types.find{|i| i.id == ci_type_id}
     subtree_ids = ci_type_obj.subtree_ids - [ci_type_id]
     ci_sub_filter = filter_data.find{|i| i[:fieldtype] == "general_ci_type"}
     subtree_ids.any? ? ci_sub_filter[:choices] = ci_types.collect{|i| [i.id,i.label] if subtree_ids.include?(i.id)}.compact 
                      : filter_data.delete(ci_sub_filter) 
  end

  def alter_ci_default_date_choices
    @date_filter.each do |date_filter| 
      if date_filter[:fieldtype].present?
        if date_filter[:fieldtype].eql?("general_created_at")
          date_filter[:choices] =  populate_date_choices(DEFAULT_TIME_PERIOD + DEFAULT_CI_TIME_PERIOD)  
        else
          date_filter[:choices] =  FUTURE_DATE_FIELD_TYPE.include?(date_filter[:fieldtype].to_sym) ? populate_date_choices(DEFAULT_TIME_PERIOD,true) : populate_date_choices(DEFAULT_TIME_PERIOD)  
        end
      end
    end
  end

  def fetch_filters
    @ci_type_filter = fetch_ci_type_filter
    @date_filter = fetch_date_filter(true)
    @filter_data = default_filters + redshift_filters 
    @op_types = REPORTS_OPERATOR_TYPES
    @op_list  = field_translator(REPORTS_OPERATOR_LIST)
  end

  def fetch_ci_type_filter
    [{ :name => "ci_type_id",    :value => I18n.t(ci_type_to_asset_type('custom_reports.cmdb.filter.ci_type_id')),         :domtype => "dropdown",                 :choices => get_ci_types_list(true),        :operatortype => "only_is" ,       :fieldtype => "default_ci_type" }]
  end

  def default_filters   
    [
        { :name => -2,              :value => I18n.t('click_to_select_filter') },
        { :name => "ci_type_id",    :value => I18n.t("custom_reports.cmdb.filter.#{i18n_key_transform(:ci_type_id)}"),      :domtype => "custom_select",            :choices => get_ci_types_list,        :operatortype => "multi_select",   :fieldtype => "general_ci_type"},
        { :name => "impact",        :value => I18n.t('custom_reports.cmdb.filter.impact'),          :domtype => "custom_select",            :choices => get_business_impact_list, :operatortype => "multi_select",   :fieldtype => "general_impact"},
        { :name => "user_id",       :value => I18n.t('custom_reports.cmdb.filter.user_id'),         :domtype => "autocomplete_dropdown",    :choices => nil,                      :operatortype => "multi_select",   :fieldtype => "general_used_by",    :url => "/search/autocomplete/requesters"},
        department_hash,
        { :name => "location_id",   :value => I18n.t('custom_reports.cmdb.filter.location_id'),     :domtype => "one_time_ajax",            :choices => nil,                      :operatortype => "multi_select",   :fieldtype => "general_location",   :url => "/itil/custom_reports/cmdb/fetch_option_list"},
        { :name => "agent_id",      :value => I18n.t('custom_reports.cmdb.filter.agent_id'),        :domtype => "custom_select",            :choices => get_agents_from_cache,    :operatortype => "multi_select",   :fieldtype => "general_managed_by"},
        { :name => "author_type",   :value => I18n.t('custom_reports.cmdb.filter.author_type'),     :domtype => "dropdown",                 :choices => get_author_type_list,      :operatortype => "single_select",  :fieldtype => "general_author_type"}
    ]
  end

  def redshift_filters
    [
      { :name => "associated_incidents_count",:value => I18n.t('custom_reports.cmdb.filter.associated_incidents_count'),:domtype => "number", :choices => nil, :operatortype => "comparison", :fieldtype => "rs_incidents_count"},
      { :name => "associated_problems_count", :value => I18n.t('custom_reports.cmdb.filter.associated_problems_count'), :domtype => "number", :choices => nil, :operatortype => "comparison", :fieldtype => "rs_problems_count"},
      { :name => "associated_changes_count",  :value => I18n.t('custom_reports.cmdb.filter.associated_changes_count'),  :domtype => "number", :choices => nil, :operatortype => "comparison", :fieldtype => "rs_changes_count"}
    ]
  end

  def level_in_core_filters
    [
      { :name => "product_id",            :value => I18n.t('custom_reports.cmdb.filter.product_id'),             :domtype => "one_time_ajax", :choices => nil,                       :operatortype => "multi_select",   :fieldtype => "default_product", :url => "/itil/custom_reports/cmdb/fetch_option_list" },
      { :name => "vendor_id",             :value => I18n.t('custom_reports.cmdb.filter.vendor_id'),              :domtype => "one_time_ajax", :choices => nil,                       :operatortype => "multi_select",   :fieldtype => "default_vendor",  :url => "/itil/custom_reports/cmdb/fetch_option_list" },
      { :name => "cost",                  :value => I18n.t('custom_reports.cmdb.filter.cost'),                   :domtype => "number",        :choices => nil,                       :operatortype => "comparison",     :fieldtype => "general_cost"    },
      { :name => "product_acq_mode",      :value => I18n.t('custom_reports.cmdb.filter.product_acq_mode'),       :domtype => "custom_select", :choices => get_product_acq_mode_list, :operatortype => "multi_select",   :fieldtype => "default_product_acq_mode"    }
    ]
  end

  def department_hash
    if Account.current.features_included?(:department_search)
      { :name => "department_id", :value => I18n.t("custom_reports.cmdb.filter.#{i18n_key_transform(:department_id)}"),   :domtype => "autocomplete_dropdown",    :choices => nil,                      :operatortype => "multi_select",   :fieldtype => "general_department", :url => "/search/autocomplete/departments" }
    else
      { :name => "department_id", :value => I18n.t("custom_reports.cmdb.filter.#{i18n_key_transform(:department_id)}"),   :domtype => "one_time_ajax",            :choices => nil,                      :operatortype => "multi_select",   :fieldtype => "general_department", :url => "/itil/custom_reports/cmdb/fetch_option_list" }
    end
  end

  def fetch_fields
    @field_data = general_prop_fields(PROPETIES_MAP)
    pre_selects = Itil::CustomReports::ConstantFactory.get_preselected_fields(module_type)
    @field_data.each{|field| field[:selected] = true if pre_selects.include?(field[:name]) }
  end

  #This method fetches both deault property fields and redshift fields
  def general_prop_fields prop_map,field_arr=[]
    prop_map.each do |prop|
      field_arr << ({
        :name       => prop[0],
        :label      => I18n.t("custom_reports.cmdb.field.#{i18n_key_transform(prop[0])}"),
        :field_type => prop[3]
        })
    end
    field_arr
  end

  def fetch_group_by_list field_arr=[]
    field_arr << {:name => "" , :label => I18n.t('none')}
    @group_by_list = field_arr + general_group_by_fields(GENERAL_PROP_MAP + DEFAULT_DATES_MAP)
  end

  def general_group_by_fields prop_map,field_arr=[]
    prop_map.each do |prop|
      field_arr << ({
        :name       => prop[0],
        :label      => I18n.t("custom_reports.cmdb.field.#{i18n_key_transform(prop[0])}"),
        :field_type => prop[3]
        }) if [:dropdown, :date].include?prop[4]#if prop[4].eql?(:dropdown)
    end
    field_arr
  end

  def fetch_chart_metrics ci_type_id=nil,ci_type_fields =[]
    @chart_data = send("#{module_type}_chart_hash",ci_type_fields,ci_type_id)
  end

  def get_ci_and_ancestry_ids type_id
    ci_type_obj =  @ci_types.find{|i| i.id == type_id}
    ci_type_obj && ci_type_obj.ancestry ? ci_type_obj.ancestry.split("/").map!(&:to_i).push(type_id) : [type_id]
  end


  def fetch_property_hash filter_arr=[], date_filter_arr=[], field_arr=[], group_by_arr=[], c_group_by_arr=[], c_metric_arr=[],c_timeline_arr=[], c_group_by_options_hash={}
    @required_ci_type_fields.each do |ci_type_id,ci_type_fields|
        ci_type_obj = @ci_types.find{|ci_type| ci_type.id==ci_type_id}
        if ci_type_obj.present?
            label_upcase = ci_type_obj.label.upcase
            t_filter_arr = []
            t_date_filter_arr = []
            t_group_by_arr    = []
            
            field_arr       << {:name => -1,:label => label_upcase,:ci_type_id => ci_type_id}
            c_group_by_hash =  {:name => ci_type_obj.name, :label => label_upcase,:elements => {}}
            c_metric_hash   =  {:name => ci_type_obj.name, :label => label_upcase,:elements => {}}
            c_timeline_hash =  {:name => ci_type_obj.name, :label => label_upcase,:elements => {}}


            ci_type_fields.each do |field|
                  field_domtype = field.dom_type.to_sym
                  fieldtype = field.field_type.to_sym
                  if FILTER_DOMTYPE.include?(field_domtype) && LEVEL_IN_CORE_MAP_FIELD_TYPES.exclude?(fieldtype)
                      if DATE_DOMTYPE.include?(field_domtype) 
                        t_date_filter_arr << date_filter_format(ci_type_obj,field) if DEFAULT_CI_DATE_FIELD_TYPE.include?(fieldtype)
                        t_filter_arr << date_filter_format(ci_type_obj,field) 
                        c_timeline_hash[:elements].merge!({ field.name.to_sym => field.label})
                      else
                        filter_hash     = format_filter(field,ci_type_obj)
                        t_filter_arr    << filter_hash
                      end
                  end

                  if FIELD_DOMTYPE.include?(field_domtype) && LEVEL_IN_CORE_MAP_FIELD_TYPES.exclude?(fieldtype) && !field.field_type.eql?("custom_text")
                      field_hash  = field_format(field) 
                      field_arr   << field_hash

                      if GROUP_BY_DOMTYPE.include?(field_domtype)
                          field_hash.delete(:nested_fields)
                          t_group_by_arr << field_hash
                          if DATE_DOMTYPE.exclude?(field_domtype) && !fieldtype.eql?(:default_installed_machine)
                              c_group_by_hash[:elements].merge!({field.name.to_sym => field.label}) 
                              c_group_by_options_hash.merge!(format_chart_group_by_options(field,ci_type_obj))
                          end
                      end
                      c_metric_hash[:elements].merge!({ field.name.to_sym => field.label}) if METRIC_DOMTYPE.include?(field_domtype) 
                  end
            end
            
            t_filter_arr.insert(0,{:name => -1,:value => label_upcase,:cls => "disabled"}) if t_filter_arr.present?
            t_date_filter_arr.insert(0,{:name => -1,:value => label_upcase,:cls => "disabled"}) if t_date_filter_arr.present?
            t_group_by_arr.insert(0,{:name => -1,:label => label_upcase}) if t_group_by_arr.present?

            filter_arr += t_filter_arr
            date_filter_arr += t_date_filter_arr
            group_by_arr += t_group_by_arr
            
            c_group_by_arr << c_group_by_hash
            c_metric_arr   << c_metric_hash
            c_timeline_arr << c_timeline_hash
        end
    end

    {:filter_list    =>  filter_arr,    :date_filter_list => date_filter_arr,
     :field_list     =>  field_arr,     :group_by_list    => group_by_arr, 
     :chart_list     => {:c_group_by_arr => c_group_by_arr,  :c_metric_arr => c_metric_arr, 
                         :c_timeline_arr => c_timeline_arr,  :c_group_by_options_hash => c_group_by_options_hash }}
  end

  def format_chart_group_by_options field,ci_type_obj
    { field.name.to_sym => {:value => field.label, :choices => get_custom_field_choices(ci_type_obj,field) }}
  end

  def format_filter field,ci_type_obj
    field_type = field.field_type.to_sym
    if FILTER_AJAX_URL_BY_FIELDTYPE.keys.include?(field_type)
      domtype = FILTER_AJAX_DOMTYPE_BY_FIELDTYPE[field_type]
      url     = FILTER_AJAX_URL_BY_FIELDTYPE[field_type]
      choices = nil
    else
      domtype = CI_TYPE_DOM_BY_UI_DOMTYPE.fetch(field.dom_type.to_sym,:dropdown)
      choices = get_custom_field_choices(ci_type_obj,field)
    end
    filter = {
      :id            => field.id,
      :name          => field.name,
      :value         => field.label,
      :fieldtype     => field.field_type,
      :domtype       => domtype,
      :choices       => choices,
      :operatortype  => CI_TYPE_DOM_BY_OPERATOR_TYPE.fetch(field.dom_type.to_sym,:dropdown),
      :nested_fields => itil_nested_fields(field,"name"),
      :ci_type_id    => field.ci_type_id,
      :column_name   => field.column_name,
      :level         => TABLE_NAME_BY_LEVEL[field.table_name.to_sym]
    }
    filter.merge!({:url => url })  if FILTER_AJAX_URL_BY_FIELDTYPE.keys.include?(field_type)
    filter
  end

  def date_filter_format ci_type_obj,field
    filter_hash =  format_filter(field,ci_type_obj)
    filter_hash.merge!(
      {
        :default_date_range => max_filter_date_range, 
        :choices            => FUTURE_DATE_FIELD_TYPE.include?(field.field_type.to_sym) ? populate_date_choices(DEFAULT_TIME_PERIOD,true) :  populate_date_choices(DEFAULT_TIME_PERIOD)
      }) 
  end

  def field_format field
      {
        :name          => field.name,
        :label         => field.label,
        :field_type    => field.field_type,
        :ci_type_id    => field.ci_type_id,
        :column_name   => field.column_name,
        :level         => TABLE_NAME_BY_LEVEL[field.table_name.to_sym],
        :nested_fields => field.field_type.eql?("nested_field") ?  cmdb_nested_fields(field) :  []
      }
  end

  def cmdb_nested_fields field, nf_arr = []
      all_fields = field.nested_fields
      all_fields.each {|n_field| nf_arr << nested_child_format(n_field)}
      nf_arr
  end

  def nested_child_format field, add_colname=false
    {:name => field.name, :label => field.label, :column_name => field.column_name, :level => TABLE_NAME_BY_LEVEL[field.table_name.to_sym]} 
  end

end
