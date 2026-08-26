class Itil::CustomReports::Contract::ContractGraphTransformer < Itil::CustomReports::GraphTransformer
	
  include Itil::CustomReports::Contract::ContractPostTransform
  include Itil::CustomReports::Contract::TransformerHelper
  include Itil::CustomReports::Constants::ContractConstants

  attr_reader :default_filter_map, :ci_filters, :contract_filters, :final_filters, :default_date_filters

	def initialize (args)
    args[:sub_module_type] = "slm"
    args[:eager_load] = false
    super(args)
    @default_filter_map   = Itil::CustomReports::ConstantFactory.get_native_filter_by_etl_fields(module_type)
    @default_date_filters = Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
    @ci_filters           = []
    @contract_filters     = []
    @final_filters        = []
	end

 	def transform_chart_metrics
    @chart_type = :pie_chart
    @aggregate_function = :count
    @aggregate_on = :compliance_status
    @group_by = :compliance_status
    query_param[:request_params][:chart_clause] = {}
  end

  def post_transform redshift_result, result_set ={}
    
    chart_labels = {:title => "Compliance Overview", :tooltip => "Software Products" }
    result_set[:title] = chart_labels[:title]
    if redshift_result && redshift_result["chart_data"].present?
      chart_data   = redshift_result["chart_data"].map{|i| i.symbolize_keys! } 
      if valid_chart_result?(chart_data)
        chart_req = {
                 :redshift_result => chart_data,
                 :chart_type      => chart_type,
                 :module_type     => "contract",
                 # :default_fields  => default_fields,
                 # :aggregate_on    => aggregate_on,
                 :aggregate_function => aggregate_function,
                 :group_by      => group_by,
                 # :time_line       => time_line,
                 # :custom_var      => @custom_var,
                 # :is_group_by_date => @is_group_by_date,
                 :start_date     => start_date,
                 :end_date       => end_date
              }

        chart_obj = (Itil::CustomReports::ConstantFactory.get_chart_class(chart_type)).new(chart_req)
       
        graph_result = chart_obj.fetch_chart_data_hash(chart_labels)
        graph_result[:formatted_graph][:data_series] = get_chart_readable_report(group_by,graph_result[:formatted_graph][:data_series])
        result_set[:graph] = graph_result[:formatted_graph]
      else
        result_set[:graph] = {}
      end
    end
    result_set
  end

  def get_chart_readable_report group_by,data_series
    group_by_attr   =  group_by.to_sym
    data_series.delete_if do |item|
      flag = false
      attr_name = item[:name]
      if attr_name.present?
        attr_value = fetch_equivalents(group_by,attr_name)
        item[:color] = fetch_compliance_color(attr_value)
      end
        attr_value.present? ? item[:name] = attr_value : flag = true
      flag
    end
    data_series
  end



end