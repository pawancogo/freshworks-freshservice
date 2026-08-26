class Itil::CustomReports::Cmdb::CmdbTableTransformer  < Itil::CustomReports::TableTransformer 
	
	include Itil::CustomReports::Cmdb::TransformerHelper
	include Itil::CustomReports::Cmdb::CmdbPostTransform
	include Itil::CustomReports::Constants::CmdbConstants
	include Asset::CiTypeToAssetType
	include Itil::CustomReports::Utils::LabelTransformer
	include Itil::CustomReports::Utils::ModuleFieldsFetcher
	attr_accessor :ci_types,:dates_field_types,:default_field_types,:filter_to_etl_map,:ci_type_fields

	def initialize(args)
		 @ci_types   		  = Account.current.ci_types.select("id,name,label,ancestry,ref_id")
		 @ci_type_fields 	  = cmdb_ci_type_fields
		 super(args)
		 @dates_field_types	  = Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(:cmdb)
		 @default_field_types = FILTER_BY_LABEL.values
		 @filter_to_etl_map   = Itil::CustomReports::ConstantFactory.get_native_filter_by_etl_fields(:cmdb)
		 
	end

	def fetch_display_filter tranformed_arr =[]
		filter_hash.each do |filter|
			operator_suffix = Itil::CustomReports::Constants::ReportConstants.translate_opertator(filter[:operator].to_sym)		
			if default_field_types.include?(filter[:fieldtype]) || filter[:fieldtype].eql?("default_ci_type")
				tranformed_arr << process_default_display(filter,operator_suffix,fetch_filter_value(filter),:name)
			elsif DATE_FILTERS.include?(filter[:fieldtype].to_sym)
				if filter[:fieldtype].to_sym.eql?(:default_report_date) && filter[:ci_type_id].present? 
					level_field = @ci_type_fields.select{|i| i.column_name == filter[:column_name] && i.table_name == "cmdb_ci_level_#{filter[:level]}_fields" && i.ci_type_id == filter[:ci_type_id].to_i}.try(:first)
					operator_suffix = ["greater_date","lesser_date"].include?(filter[:operator]) ? I18n.t("custom_reports.operator.show.stripped.#{filter[:operator]}") : ""
					tranformed_arr << process_level_display(filter,operator_suffix,fetch_filter_value(filter),level_field)
				else
					trans_key = filter[:ci_type_id].present? ? :fieldtype : :name
					tranformed_arr << process_default_display(filter,operator_suffix,fetch_filter_value(filter),trans_key)
				end		
			else
				level_field = @ci_type_fields.select{|i| i.name == filter[:name]}.try(:first)
				#Hack - Changing the field type for default level field dropdown values to fetch the equivalents properly 
				#Instead of having many fieldtype checks, check the domtype and send as custom_dropdown fieldtype
				filter[:fieldtype] = "custom_dropdown" if level_field && level_field.dom_type.eql?("dropdown") && LEVEL_FIELD_PICKERS.exclude?(filter[:fieldtype].to_sym)
				level_filter = process_level_display(filter,operator_suffix,filter[:value],level_field)
				tranformed_arr << level_filter if level_filter.present?
			end
		end
		tranformed_arr
	end

	def fetch_filter_value filter
		if filter[:value].is_a?(Array)
			#vel -  don't call fetch_equivalents method for each field,call it once for all fields
			filter[:value].collect{|i| i.eql?("-1") ? I18n.t('none') : fetch_equivalents(filter[:fieldtype],i,filter[:ci_type_id])}.compact.join(",")
		else
			fetch_equivalents(filter[:fieldtype],filter[:value],filter[:ci_type_id])
		end
	end

	def process_default_display filter,operator_suffix,value,trans_key
		display_name = I18n.t("custom_reports.cmdb.filter.#{i18n_key_transform(filter[trans_key])}")
		display_name = display_name + " " + operator_suffix if operator_suffix.present? 
		{
			:name 	  => display_name,
			:operator => filter[:operator],
			:value 	  => value.present? ? value : I18n.t('none'),
			:is_date  => DATE_FILTERS.include?(filter[:fieldtype].to_sym)
		}
	end

	def process_level_display filter,operator_suffix,value,level_field,disp_filter = {}
		if level_field
			display_name = level_field.label
			display_name = display_name + " " + operator_suffix if operator_suffix.present? 
			value = fetch_level_field_value(filter,level_field,value)
			disp_filter = {
				:name 	  		=> display_name,
				:operator 		=> filter[:operator],
				:value 	  		=> value.present? ? value : I18n.t('none'),
				:is_date  		=> level_field.col_type.eql?("date"),
				:nested_fields 	=> value.present? && filter[:rule_type].present? ? fetch_nested_display_filter(level_field,filter) :  {}
			} 
		end
		disp_filter
	end

	def fetch_level_field_value filter,level_field,value
		case filter[:fieldtype]
			when "custom_checkbox"
				I18n.t(CHECKBOX_OPTIONS_KEY_BY_TEXT[filter[:operator].to_sym])
			when "nested_field"
				filter[:pick_val].is_a?(Array) ? filter[:pick_val].join(",") : filter[:pick_val] #For Level 1
			else	
				value.is_a?(Array) ? filter[:value].collect{|i| i.eql?("-1") ? I18n.t('none') : fetch_equivalents(filter[:fieldtype],i,filter[:ci_type_id],level_field)}.compact.join(",") :
				value.eql?("-1") ? I18n.t('none') : fetch_equivalents(filter[:fieldtype],value,filter[:ci_type_id],level_field)			
		end

	end

	def fetch_nested_display_filter field_obj,filter,nested_arr =[]
		nested_fields = field_obj.nested_fields
		operator_suffix = Itil::CustomReports::Constants::ReportConstants.translate_opertator(filter[:operator].to_sym)
		if  !filter[:value].eql?("0") 
			filter[:nested_rules].each do |nf| #For Level 2,3
				nested_obj = nested_fields.select{|i| i.name == nf[:name]}
				display_name = nested_obj.first.label
				nf[:operator] = "is" unless nf[:operator]#Handles for all old reports with nested filters as we haven't stored operator for them
				nested_operator_suffix = Itil::CustomReports::Constants::ReportConstants.translate_opertator(nf[:operator].to_sym)
				display_name = display_name + " " + nested_operator_suffix if nested_operator_suffix.present? 	
				nested_arr << {
					:name 	  => display_name,
					:operator => nf[:operator],
					:value	  => nf[:pick_val].is_a?(Array) ? nf[:pick_val].join(",") : nf[:pick_val],
					} if nested_obj.present? && !nf[:value].eql?("0")
			end 
		end
		nested_arr
	end


	def transform_table_group_by
		field_hash << table_group_by if !field_hash.find{|i| i[:name] == table_group_by[:name]}.present? 
		table_group_by[:actual_name] = table_group_by[:name]
		if default_field_types.include?(table_group_by[:field_type])
			table_group_by[:name] = filter_to_etl_map[table_group_by[:name].to_sym] 
		elsif table_group_by.has_key?(:ci_type_id)
			table_group_by[:name] = table_group_by[:column_name]
			query_param[:request_params][:ci_field_levels] << table_group_by[:level] if query_param[:request_params][:ci_field_levels].exclude?(table_group_by[:level])
		end
	end

end
