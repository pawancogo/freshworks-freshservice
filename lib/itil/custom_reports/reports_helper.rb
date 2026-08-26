# frozen_string_literal: true

module Itil::CustomReports::ReportsHelper
	include Itil::CustomReports::Constants::ReportConstants
	include Itil::CustomReports::DateConverter

  def get_data_from_reports_server(api_params)
    newrelic_begin_rescue(api_params) do
      response = CustomReportsProxy.new(
          payload: api_params,
          url: ReportsAppConfig::ITIL_CUSTOM_REPORTS_URL
        ).call
      response.body['result']
    end
  end

  def execute_query_on_reports_server(api_params)
    newrelic_begin_rescue(api_params) do
      response = CustomReportsProxy.new(
          body: api_params,
          url: ReportsAppConfig::ITIL_REPORT_EXEC_QUERY_URL
        ).call
      HelpdeskReports::Logger.log("Reports Query Execution succeeded, API Params = #{api_params.to_json},
        Command Status = #{response.body['command_status']}")
    end
  end

	def get_count_and_table_data paginate_data, filter_list=[], field_list=[], table_group_by=[], current_export_format="pdf"
		stateless_request = construct_stateless_request([:get_count,:table],paginate_data,filter_list,field_list,table_group_by,current_export_format)
		transformer_obj = Itil::CustomReports::ConstantFactory.get_table_transformer_class(current_module).new(stateless_request)
		if transformer_obj.validate_request 
			transformer_obj.pre_transform
			redshift_result = get_data_from_reports_server(stateless_request)
			redshift_result["table_data"] = transformer_obj.post_transform(redshift_result) if redshift_result && redshift_result["count"].to_i != 0  
		end
		redshift_result || {}
	end


    #vel - table_group_by=[] make this variable as hash of variables, means, it can contain group by,sort by etc
	def get_table_data paginate_data, filter_list=[], field_list=[], table_group_by=[],current_export_format="pdf"
		stateless_request = construct_stateless_request([:table],paginate_data,filter_list,field_list,table_group_by,current_export_format)
		transformer_obj = Itil::CustomReports::ConstantFactory.get_table_transformer_class(current_module).new(stateless_request)
		if transformer_obj.validate_request 
				transformer_obj.pre_transform
				redshift_result = get_data_from_reports_server(stateless_request.merge({read_timeout: 180})) # Call by reference changes query param as well	
				result =  (redshift_result && redshift_result["table_data"].present?) ? transformer_obj.post_transform(redshift_result) : {}
		end
		result || {}
	end

	def get_chart_data
		stateless_request = construct_stateless_request([:chart],{},@c_report.filter_hash,[],[],@c_report.chart_metrics,"pdf")
		transformer_obj = Itil::CustomReports::ConstantFactory.get_graph_transformer_class(current_module).new(stateless_request)
		if transformer_obj.validate_request 
			transformer_obj.pre_transform
			redshift_result = get_data_from_reports_server(stateless_request) # Call by reference changes query param as well				
			chart_result = transformer_obj.post_transform(redshift_result) 
		end
		chart_result || {}
	end

	def get_transformed_filter 
		stateless_request = construct_stateless_request([:table],{},@c_report.filter_hash,[])
   		transformer_obj = Itil::CustomReports::ConstantFactory.get_table_transformer_class(current_module).new(stateless_request)
   		transformer_obj.fetch_display_filter
	end

	def construct_stateless_request rep_action,paginate_data = {}, filter_list = [], field_list = [], table_group_by = [] ,chart_metrics = [],is_eager_load = true,current_export_format
		stateless_request = {
	      	:account_id       => (defined? current_account)? current_account.id : Account.current.id,
	      	:user_id          => User.current.try(:id),
	      	:module_type      => (defined? current_module)? current_module : "change",
	      	:report_action    => rep_action,
	      	:eager_load 	  => is_eager_load,
	      	:is_pdf			  => true,
	      	:request_params   => {
					      		:selected_filters => filter_list.clone,
					      		:selected_fields  => field_list.clone,
					      		:table_group_by   => table_group_by,
					      		:chart_metrics    => chart_metrics,
					      		:paginate_data    => paginate_data,
					      		:current_user_tz  => Time.zone.name
	  							},
	  		:current_export_format => current_export_format 
    	}
    	stateless_request[:request_params][:report_object] = @c_report ? @c_report.dup : nil if current_module.eql?("ticket") #Added for Service Request Reports
    	stateless_request
	end

end