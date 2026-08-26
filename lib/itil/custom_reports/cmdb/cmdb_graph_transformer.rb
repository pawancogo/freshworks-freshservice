class Itil::CustomReports::Cmdb::CmdbGraphTransformer < Itil::CustomReports::GraphTransformer

	include Itil::CustomReports::Cmdb::TransformerHelper
	include Itil::CustomReports::Constants::CmdbConstants
	include Itil::CustomReports::Cmdb::CmdbPostTransform
	include Itil::CustomReports::Cmdb::CmdbChartMetrics
	include Itil::CustomReports::Utils::ModuleFieldsFetcher
	
	attr_accessor :ci_types,:dates_field_types,:default_field_types,:filter_to_etl_map

	DEFAULT_CORE_HITS = [:asset_id,:deleted,:ci_type_id]

	def initialize(args)
		 #vel  - lets cache these in report redis & use across
		 @ci_types   		  =  Account.current.ci_types.select("id,name,label,ancestry,ref_id")
		 @ci_type_fields 	  =  cmdb_ci_type_fields

		 super(args)
		 #vel - check dates_field_types variable needed?
		 @dates_field_types	  = Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
		 @default_field_types = FILTER_BY_LABEL.values		 
		 @filter_to_etl_map   = Itil::CustomReports::ConstantFactory.get_native_filter_by_etl_fields(module_type)
		 @custom_var 		  = {}
	end

	def transform_chart_metrics field_diff={},levels=[]
		extract_chart_metrics
		field_diff[:default_fields] = DEFAULT_CORE_HITS
		query_param[:request_params][:chart_clause] = {}
		{:group_by => group_by,:time_line => time_line, :aggregate_on => aggregate_on}.each do |key,value|
			if value
				if default_fields.include?(value.to_sym)
					transformed_value = default_fields[value.to_sym] 
					field_diff[:default_fields] << transformed_value  if transformed_value && field_diff[:default_fields].exclude?(transformed_value)
				else #Level field
					required_field = @ci_type_fields.select{|i| i.name == value}.first
					if required_field.present? 
						query_param[:request_params][:chart_clause][:grp_by_field_type] = required_field.field_type if key.eql?(:group_by) 
						transformed_value = required_field.column_name
						level_no = TABLE_NAME_BY_LEVEL[required_field.table_name.to_sym]
						levels << level_no
						level_hash = { :name  => value, :column_name => transformed_value, :level => level_no, :field_type => required_field.field_type }
						field_diff.has_key?(:level_fields) ? field_diff[:level_fields] << level_hash : field_diff[:level_fields] = [level_hash]
						@custom_var[key.to_sym]  = required_field
					end
				end
				eval("@#{key.to_s} = transformed_value") if transformed_value
			end
		end
		
		query_param[:request_params][:ci_field_levels] = (query_param[:request_params][:ci_field_levels] + levels).uniq
		query_param[:request_params][:chart_clause].merge!(fetch_transformed_clause.merge(field_diff))
	end


	def title_translate in_operator
		default_field_name = default_fields.merge(AGGREGATE).merge!(:asset_id => "Asset")
		default_field_name.merge!({:asset_id => I18n.t("custom_reports.graph.#{module_type}.#{in_operator}.asset_id")})
		value = "#{eval(in_operator.to_s)}"
		if default_field_name.has_key?(value.to_sym)
			value = i18n_key_transform(value)
			return  I18n.t("custom_reports.graph.#{module_type}.#{in_operator}.#{value}")
		else
			cust_hash = @custom_var[in_operator.to_sym]
			return cust_hash.label if cust_hash.present?
		end
	end


	def post_transform redshift_result
		if redshift_result && redshift_result["chart_data"].present?
			chart_data   = redshift_result["chart_data"].map{|i| i.symbolize_keys! }
			to_change = ([:group_by,:aggregate_on,:timeline] & @custom_var.keys)
			if to_change.any?
				to_change.each do |ch|
					ch_hash = @custom_var[ch]
					column_name = ch_hash.column_name
					level = TABLE_NAME_BY_LEVEL[ch_hash.table_name.to_sym]
					alias_name = "l#{level}_#{column_name}".to_sym
					chart_data.each do |data|
						if data.keys.include?(alias_name.to_sym)
							data.merge!({column_name => data[alias_name]})
							data.delete(alias_name)
						end
					end
				end
			end
		end
		super
	end


	def group_by_date_check group_by_on
		@is_group_by_date = chart_type.eql?(:line_chart) || ((group_by_on =~ /^datetime/) == 0) ? true : false || DATE_FILTER_BY_LABEL.has_key?(group_by)
	end


end