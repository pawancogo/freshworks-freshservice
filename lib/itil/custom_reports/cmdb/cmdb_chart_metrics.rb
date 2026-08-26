module Itil::CustomReports::Cmdb::CmdbChartMetrics
  
  include Itil::CustomReports::Constants::ReportConstants
  include Itil::CustomReports::Constants::CmdbConstants
  include Asset::CiTypeToAssetType
  include Itil::CustomReports::Utils::LabelTransformer

    #NOTE:- Group By includes (Custom Dropdown,Custom Date,Custom Checkbox) ,
  #     Timeline includes (Custom Date), 
  #       Metrics such as SUM and AVG includes (Custom Number,Custom Decimal) 


  AGGREGATE = {
    :count => 'custom_reports.graph.changes.aggregate_function.count',
    :sum   => 'custom_reports.graph.changes.aggregate_function.sum',
    :avg   => 'custom_reports.graph.changes.aggregate_function.avg'
  }

  GROUP_BY = {
    :ci_type_id    => 'custom_reports.graph.cmdb.group_by.ci_type_id',
    :impact        => 'custom_reports.graph.cmdb.group_by.impact',
    :department_id => 'custom_reports.graph.cmdb.group_by.department_id',
    :location_id   => 'custom_reports.graph.cmdb.group_by.location_id',
    :agent_id      => 'custom_reports.graph.cmdb.group_by.agent_id',
    :author_type   => 'custom_reports.graph.cmdb.group_by.author_type',
  }

  LEVEL_IN_CORE_GROUP_BY = {
    :product_id       => 'custom_reports.graph.cmdb.group_by.product_id',
    :vendor_id        => 'custom_reports.graph.cmdb.group_by.vendor_id',
    :product_acq_mode => 'custom_reports.graph.cmdb.group_by.product_acq_mode',
  }

  METRIC = {}

  TIME_LINE = {
    :created_at => 'custom_reports.graph.cmdb.time_line.created_at'
  }

  COUNT_AGGR = {
    :asset_id => 'custom_reports.graph.cmdb.aggregate_on.asset_id'
  }

  SUM_AGGR = {
    :associated_incidents_count =>  'custom_reports.graph.cmdb.aggregate_on.associated_incidents_count',
    :associated_problems_count  =>  'custom_reports.graph.cmdb.aggregate_on.associated_problems_count',
    :associated_changes_count   =>  'custom_reports.graph.cmdb.aggregate_on.associated_changes_count'
  }

  AVG_AGGR = {
    :associated_incidents_count =>  'custom_reports.graph.cmdb.aggregate_on.associated_incidents_count',
    :associated_problems_count  =>  'custom_reports.graph.cmdb.aggregate_on.associated_problems_count',
    :associated_changes_count   =>  'custom_reports.graph.cmdb.aggregate_on.associated_changes_count'
  }

  LEVEL_IN_CORE_AGGR = {
    :cost =>  'custom_reports.graph.cmdb.aggregate_on.cost'
  }

  def cmdb_chart_axes field_types =[]
    FIELD_TYPE.each do |k,v|
      field_hash = "Itil::CustomReports::Cmdb::CmdbChartMetrics::#{k.to_s.upcase}".constantize
      fields = field_translator(field_hash,k)
      if k.eql?(:group_by)
        LABEL_TRANSFORM_FIELDS.each do |element|
          fields[element] = I18n.t("custom_reports.cmdb.field.#{i18n_key_transform(element)}") if fields.has_key?(element)
        end
      end
      field_types.push({ :field_type => v,:fields => format_aggregate(fields)})
    end
    field_types
  end

  def custom_graph_fields_options cust_fields, input_ci_type=nil, cust_options = {}
    return cust_options if input_ci_type.nil?
    self_n_parent_ids = get_ci_and_ancestry_ids(input_ci_type)
    cust_fields.each do |ci_type_id,fields| 
      if self_n_parent_ids.include?(ci_type_id) 
        fields.each do |c_field|
          cust_options[c_field[:name]] = {
            :value   => c_field[:label],
            :choices => c_field.picklist_values.collect{|i| [i[:id],i[:value]]} 
          } if c_field[:col_type].eql?('dropdown') && !c_field[:field_type].eql?('nested_field')
        end
      end
    end
    cust_options
  end


  def cmdb_chart_hash cust_fields=[],ci_type_id=nil
    msp_enabled = Account.current.try(:features_included?, :msp_plugin)
    {
      :chart_type_hash  => CHART_TYPE_SYM_BY_ID,
      :field_type_hash  => FIELD_TYPE,
      :aggregates       => field_translator(AGGREGATE),
      :axes_hash        => cmdb_chart_axes,
      :count_aggr       => format_aggregate(field_translator(COUNT_AGGR)),
      :sum_aggr         => format_aggregate(field_translator(SUM_AGGR)),
      :average_aggr     => format_aggregate(field_translator(AVG_AGGR)),
      :attributes_for_groupby_option => {
          :ci_type_id       => { :value => I18n.t("custom_reports.cmdb.field.ci_type_id"), :choices => get_ci_types_list },
          :impact           => { :value => I18n.t("custom_reports.cmdb.field.impact"),        :choices => get_business_impact_list},
          :department_id    => { :value => I18n.t("custom_reports.cmdb.field.department_id"), :choices => get_department_list},
          :location_id      => { :value => I18n.t("custom_reports.cmdb.field.location_id"),     :choices => get_location_list},
          :agent_id         => { :value => I18n.t("custom_reports.cmdb.field.agent_id"),      :choices => get_agents_from_cache},
          :author_type      => { :value => I18n.t("custom_reports.cmdb.field.author_type"),     :choices => get_author_type_list},
          :product_acq_mode => { :value => I18n.t("custom_reports.cmdb.field.product_acq_mode"),  :choices => get_product_acq_mode_list}
      }
    }
  end

  def format_aggregate aggr
    [{ :name  => "default_elements", :elements => aggr}]
  end

  # TODO:- To change functions like below, if needed - Ramya
  # def default_group_by group_by = {}
  #   GENERAL_PROP_MAP.each { |prop| group_by[prop[0]] = I18n.t("custom_reports.cmdb.field.#{prop[0]}") if prop[4].eql?(:dropdown)}
  #   group_by
  # end

  def add_level_in_core_chart_fields
    @chart_data[:axes_hash].each {|axes| axes[:fields][default_index(axes[:fields])][:elements] = axes[:fields][default_index(axes[:fields])][:elements].merge(field_translator(LEVEL_IN_CORE_GROUP_BY)) if axes[:field_type].eql?(2)}
    @chart_data[:sum_aggr][default_index(@chart_data[:sum_aggr])][:elements] = @chart_data[:sum_aggr][default_index(@chart_data[:sum_aggr])][:elements].merge(field_translator(LEVEL_IN_CORE_AGGR))
    @chart_data[:average_aggr][default_index(@chart_data[:average_aggr])][:elements] = @chart_data[:average_aggr][default_index(@chart_data[:average_aggr])][:elements].merge(field_translator(LEVEL_IN_CORE_AGGR))
    @chart_data[:attributes_for_groupby_option].merge!(
      :product_id  => { :value => I18n.t("custom_reports.cmdb.field.product_id"),   :choices => get_product_list },
      :vendor_id   => { :value => I18n.t("custom_reports.cmdb.field.vendor_id"),    :choices => get_vendor_list }
    )
  end

  def default_index list=[]
    list.find_index{|i| i[:name] == "default_elements"}
  end
end
