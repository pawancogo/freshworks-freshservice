module Itil::CustomReports::Contract::ContractChartMetrics
  include Itil::CustomReports::Constants::ReportConstants
  
  GROUP_BY = { :compliance_status => 'custom_reports.graph.contract.group_by.compliance_status',}

  
   AGGREGATE = {
    :count   => 'custom_reports.graph.contract.aggregate_function.count',
  }

  COUNT_AGGR = {
    :asset_id => 'custom_reports.graph.contract.aggregate_on.asset_id' #ToDo @biv
  }

  SUM_AGGR = {}
  AVG_AGGR = {}
  TIME_LINE = {}
  METRIC = {}
 
  
  def contract_chart_axes custom_fields, field_types =[]
    FIELD_TYPE.each do |k,v|
        field_hash = "Itil::CustomReports::Contract::ContractChartMetrics::#{k.to_s.upcase}".constantize
        fields = field_translator(field_hash)
        fields = fields.merge(custom_fields[:c_group_by_arr]) if k.eql?(:group_by)
        fields = fields.merge(custom_fields[:c_timeline_arr]) if k.eql?(:time_line)
        fields = format_aggregate(fields)               
      field_types.push({:field_type => v,:fields => fields})
    end

    field_types
  end

  def contract_chart_hash cust_fields
    formatted_cust_fields = custom_graph_fields(cust_fields)
    sum_of_fields = field_translator(SUM_AGGR)
    avg_of_fields = field_translator(AVG_AGGR)
    custom_metric = formatted_cust_fields[:c_metric_arr]
    {
      :chart_type_hash  => {:pie_chart=>4}, #CHART_TYPE_SYM_BY_ID
      :field_type_hash  => FIELD_TYPE,
      :axes_hash      => contract_chart_axes(formatted_cust_fields),
      :sum_aggr       => custom_metric.present? ? format_aggregate(sum_of_fields.merge(custom_metric)) :  format_aggregate(sum_of_fields), #ToDo @biv
      :count_aggr     => format_aggregate(field_translator(COUNT_AGGR)),
      :average_aggr   => custom_metric.present? ? format_aggregate(avg_of_fields.merge(custom_metric)) :  format_aggregate(avg_of_fields),  #ToDo @biv
      :aggregates     => field_translator(AGGREGATE),
      :attributes_for_groupby_option => {}.merge!(formatted_cust_fields[:c_group_by_options_hash])
    }
  end


  def custom_graph_fields cust_fields,c_group_by={},c_timeline={},c_metric={},c_group_by_options_hash = {}
    {:c_group_by_arr => c_group_by,:c_timeline_arr => c_timeline, 
     :c_metric_arr => c_metric,   :c_group_by_options_hash => c_group_by_options_hash}
  end
  
  def fetch_groupby_attr_options field,field_type
    field_type.eql?(:custom_checkbox) ? CHECKBOX_OPTIONS.collect{|i| [i[0],I18n.t("custom_reports.checkbox.#{i[1]}")]} :
                        field.picklist_values.collect{|i| [i[:id],i[:value]]}
  end

  
  TABLE_GROUP_BY = [:priority,:impact,:status,:risk,:change_type,:approval_status,:group,:agent,:requester] 

  def self.get_group_by_list list=[]
    list << {:name => -1, :label => I18n.t('none')}
    TABLE_GROUP_BY.each{|i| list << {:name => i, :label => I18n.t("custom_reports.changes.#{i}"),:field_type => "default_fields" } }
    TIME_LINE.each{|k,v| list << {:name => k, :label => I18n.t(v), :field_type => "default_fields" }}
    list
  end

  def format_aggregate aggr
    [{ :name  => "default_elements", :elements => aggr}]
  end

end