class Itil::CustomReports::GraphTransformer < Itil::CustomReports::ReportsTransformer

	attr_reader :chart_type,:chart_hash,:aggregate_function,:special_fields,:default_fields,:module_type
	attr_accessor :query_param,:group_by,:aggregate_on,:time_line,:is_group_by_date

	def initialize(args)
		@query_param = args
		@module_type = args[:module_type]
		@chart_hash = args[:request_params][:chart_metrics]
		@default_fields = Itil::CustomReports::ConstantFactory.get_native_fields_by_etl_fields(args[:module_type])
		@special_fields = Itil::CustomReports::ConstantFactory.get_post_transform_special_fields(args[:module_type])
		super(args)
	end

	def pre_transform
		transform_filter
		transform_chart_metrics
	end

	def post_transform redshift_result, result_set ={}
		chart_labels = grab_chart_labels
		result_set[:title] = chart_labels[:title]
		if redshift_result && redshift_result["chart_data"].present?
			chart_data   = redshift_result["chart_data"].map{|i| i.symbolize_keys! } 
			if valid_chart_result?(chart_data)
				chart_result = special_fields.include?(aggregate_on.to_sym) ? post_transform_data_series(chart_data) :  chart_data
				chart_req = {
							 :redshift_result => chart_result,
							 :chart_type  	  => chart_type,
							 :module_type     => module_type,
							 :default_fields  => default_fields,
						     :aggregate_on    => aggregate_on,
						     :aggregate_function => aggregate_function,
						     :group_by  	  => group_by,
						     :time_line       => time_line,
						     :custom_var  	  => @custom_var,
						     :is_group_by_date => @is_group_by_date,
						     :start_date	   => start_date,
						     :end_date 		   => end_date
						  }

				chart_obj = (Itil::CustomReports::ConstantFactory.get_chart_class(chart_type)).new(chart_req)
				# reformed_name = Itil::CustomReports::Constants::ReportConstants::CHART_TYPE_SYM_BY_CLASS[chart_type]
				# chart_obj = "Itil::CustomReports::Chart::#{reformed_name}".constantize.new(chart_req)

				graph_result = chart_obj.fetch_chart_data_hash(chart_labels)

				if chart_type.eql?(:line_chart)
					graph_result[:formatted_graph][:data_series].map{|trend,series| get_chart_readable_report(group_by,series)}
				elsif !@is_group_by_date
					graph_result[:formatted_graph][:data_series] = get_chart_readable_report(group_by,graph_result[:formatted_graph][:data_series]) if !@is_group_by_date
				end
				result_set[:graph] = graph_result[:formatted_graph]
			else
				result_set[:graph] = {}
			end
		end
		result_set
	end
	
	def valid_chart_result? chart_data
	   !(chart_data.count == 1 && chart_data.first[group_by.to_sym].eql?("-1"))
	end

	def transform_chart_metrics
		extract_chart_metrics
		query_param[:request_params][:chart_clause] = {}
		@custom_var = custom_fields_name_vs_col_name
		{:group_by => group_by,:time_line => time_line, :aggregate_on => aggregate_on}.each do |key,value|
			if value && !default_fields.include?(value.to_sym) 
				transformed_value = nil
				if @custom_var[value].present?
					transformed_value = @custom_var[value]
					query_param[:request_params][:chart_clause][:grp_by_field_type] = @custom_var[value][:field_type]  if key.eql?(:group_by)
				end
				transformed_value = @custom_var[value].present? ?  @custom_var[value][:column_name] : nil
				eval("@#{key.to_s} = transformed_value")
			end
		end
		query_param[:request_params][:chart_clause].merge!(fetch_transformed_clause)
	end
	
	def custom_fields_name_vs_col_name custom_hash = {}
		[group_by,time_line,aggregate_on].each do |item|
			if item && !default_fields.has_key?(item.to_sym)
				selected_val = @custom_fields.find{|i| i.name == item}
				custom_hash[item] = {:column_name => selected_val.column_name, :label => selected_val.label,:field_type => selected_val.field_type }if selected_val.present?
			end
		end
		custom_hash
	end
	

	def fetch_transformed_clause 

		group_by_on = chart_type.eql?(:line_chart) ? time_line : group_by
		group_by_date_check group_by_on

		clause  = {
			:chart_type   => chart_type,
			:metric       => aggregate_function,
			:aggregate_on => aggregate_on,
			:group_by 	  => group_by_on,
			:group_by_list => [{:attr_name  => group_by_on, 
							   :attr_func  => is_group_by_date ?  "TRUNC" : nil  ,
							   :alias_name => group_by_on }],
			:order_by	  => group_by,
			:is_group_by_date => @is_group_by_date
		}
			clause[:group_by_list] << {:attr_name  => group_by,
								       :attr_func  => is_group_by_date ?  "TRUNC" : nil ,
								       :alias_name => group_by}  if chart_type.eql?(:line_chart)
		return clause
	end

	def group_by_date_check group_by_on
		date_attributes = Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
		@is_group_by_date =  chart_type.eql?(:line_chart) || date_attributes.include?(group_by_on.to_sym) ||((group_by_on =~ /^datetime/) == 0) ? true : false 
	end

	def extract_chart_metrics
		chart_hash.each do |item|
			item.each do |key,value|
				if (key.to_sym).eql?(:chart_type)
					@chart_type = CHART_TYPE_SYM_BY_ID.key(value)
				else
				     field_type = FIELD_TYPE.key(value[:field_type]) || FIELD_TYPE.key(value["field_type"]) 
				     case field_type
				     	    when :aggregate 
			                  	@aggregate_function = value[:aggregate]
			                  	@aggregate_on = value[:field_name]
            				when :group_by 
			                  	@group_by = value[:field_name]
            				when :metric 
            					#TODO:- To add metrics later
				            when :time_line   
				            	@time_line = value[:field_name]  
				     end
				end
			end
		end
	end

	def grab_chart_labels labels={}
		labels[:title] = grab_title
		labels[:tooltip] = title_translate(:aggregate_on)
		if !chart_type.eql?(:pie_chart)
			labels[:y_axis_label]  = "#{title_translate(:aggregate_function)} #{title_translate(:aggregate_on)}"
			labels[:x_axis_label] = chart_type.eql?(:line_chart) ? title_translate(:time_line) : title_translate(:group_by)
		end
		labels
	end

	def grab_title
		"#{title_translate(:aggregate_on)} by #{title_translate(:group_by)}"
	end

	def field_display_names
		default_fields.merge(("Itil::CustomReports::#{module_type.capitalize}::#{module_type.capitalize}ChartMetrics::AGGREGATE").constantize)
	end

	def title_translate operator
		default_field_name = field_display_names
		value = "#{eval(operator.to_s)}"
		if default_field_name.include?(value.to_sym)
			return  I18n.t("custom_reports.graph.#{module_type.pluralize}.#{operator}.#{value}")
		else
			cust_value = @custom_var.values.find{|i| i[:column_name] == value}
			return cust_value[:label] if cust_value.present?
		end
	end


	def post_transform_data_series redshift_result
		redshift_result.each do |record|
			value = record[aggregate_function.to_sym]
			record[aggregate_function.to_sym] =  fetch_equivalents(aggregate_on.to_sym,value) if value.present?
		end
	end


   def fetch_item_color name
		 if name.present?
			 name = name.downcase.gsub(" ","_").to_sym if group_by.to_sym != :change_type
			 fetch_color(group_by.to_sym, name)
		 end
   end

end

