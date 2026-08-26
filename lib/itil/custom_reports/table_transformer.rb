class Itil::CustomReports::TableTransformer < Itil::CustomReports::ReportsTransformer
	
	include Itil::CustomReports::DateConverter

	attr_reader :table_columns,:is_eager_load,:table_group_by,:default_fields
	attr_accessor :field_hash,:query_param

	def initialize(args)
		@query_param	= args
		@is_eager_load  = args[:eager_load]
		@field_hash 	= args[:request_params][:selected_fields].map{|i| i.respond_to?(:symbolize_keys!) ? i.symbolize_keys! : i}
		@table_group_by = args[:request_params][:table_group_by].respond_to?(:symbolize_keys!) ? args[:request_params][:table_group_by].symbolize_keys! : args[:request_params][:table_group_by]
		@default_fields = Itil::CustomReports::ConstantFactory.get_native_fields_by_etl_fields(args[:module_type].to_sym)
		@current_export_format = args[:current_export_format]
		super(args)
	end

	def pre_transform
		transform_filter
		transform_table_group_by if table_group_by.present?
		if is_eager_load
			query_param[:request_params][:table_columns] = {}
			query_param[:request_params][:table_columns][:etl_hits] = fetch_eager_load_fields
		else
			transform_field	
		end			
	end

	def post_transform redshift_result
		return [] if redshift_result["table_data"].empty?
		report_hash = redshift_result["table_data"].map{|i| i.symbolize_keys! } if redshift_result["table_data"]
		if is_eager_load
			return fetch_from_local_db(report_hash)
		else
			return get_readable_report(report_hash) 
		end
	end

	def transform_table_group_by
		field_hash << table_group_by if !field_hash.find{|i| i[:name] == table_group_by[:name]}.present? 
		if default_fields.values.include?(table_group_by[:name].to_sym)
				table_group_by[:actual_name] =  table_group_by[:name]
				table_group_by[:name] = default_fields.key(table_group_by[:name].to_sym)
		else
			req_field = custom_fields.find{|i| i.name == table_group_by[:name]}
			if  req_field.present?
				table_group_by[:actual_name] = table_group_by[:name]
				table_group_by[:name] = req_field.column_name 
			end
		end
	end

	def fetch_eager_load_fields
		Itil::CustomReports::ConstantFactory.get_eager_load_fields(module_type)
	end

	def transform_field
		field_hash.each do |field|
			#vel -  i think, we are doing the below part in few places (identifying the field/attribute type), we can have it in common place and use it -> To be taken later
			if default_fields.has_value?(field[:name].to_sym)
				field[:name] = default_fields.key(field[:name].to_sym) 
			elsif ALLOWED_C_FIELDS_FOR_TABLE.include?(field[:field_type].to_sym)
				field_obj = custom_fields.find{|i| i.field_type == field[:field_type] && i.name == field[:name]}
            	if field_obj
            	# All custom fields (6/8) and Nested field level 1 handled here
            	field[:name] = field_obj.column_name
	            	if field[:field_type].eql?("nested_field")
	            		nested_fields = field_obj.nested_fields
	            		field[:nested_fields].each do |nf|
	            			nf.symbolize_keys!
	            			nf_object = []
	            			nested_fields.each{|i|  nf_object = i if i.name == nf[:name]}
	            			nf[:name] = nf_object.column_name if nf_object.present?
	            		end
	            	end
            	end
			end
		end

		#vel -  i think, we can avoid this get_fields_arr method, we can find out the local_hits in above method itself - lets discuss -> To be taken later
		@table_columns = get_fields_arr
		query_param[:request_params][:table_columns] = table_columns
	end

	def get_fields_arr etl_fields = [],local_hits=[]
		field_hash.each do |field|
			if [:default_description,:default_subject].include?(field[:field_type].to_sym)
				local_hits << field[:name].to_sym
			else
				etl_fields << field[:name].to_sym
				if field[:field_type].eql?("nested_field")
					field[:nested_fields].each do |nf| 
						nf.symbolize_keys!
						etl_fields << nf[:name].to_sym
					end
				end
			end
		end
		{:etl_hits => etl_fields << :change_id ,:local_hits => local_hits }
	end

	def get_custom_fields_name_vs_col_name custom_hash = {}

		#vel -  i guess, the same above method can be re-used here -> To be taken later
		field_hash.each do |field|
			if ALLOWED_C_FIELDS_FOR_TABLE.include?(field[:field_type].to_sym)
				field_obj= @custom_fields.find{|i| i.field_type == field[:field_type] && i.column_name == field[:name]} 
				custom_hash[field_obj.column_name.to_sym] = field_obj.name if field_obj.present?
				if (field[:field_type].to_sym).eql?(:nested_field)
					nested_fields = field_obj.nested_fields
					field[:nested_fields].each do |nf|
						nf = nf.symbolize_keys
						nf_object = []
	            		nested_fields.each{|i|  nf_object = i if i.column_name == nf[:name]}
	            		custom_hash[nf_object.column_name.to_sym] = nf_object.name.to_sym  if nf_object.present?
					end
				end
			end 
		end
		custom_hash
	end

	def fetch_display_filter tranformed_arr =[]
		filter_map        = get_filter_map
		default_filter    = field_translator(filter_map)
		transform_fields  = Itil::CustomReports::ConstantFactory.get_native_fields_by_etl_fields(module_type)
		filter_dates 	  = Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
		filter_hash.each do |c_filter|	
			operator_suffix = Itil::CustomReports::Constants::ReportConstants.translate_opertator(c_filter[:operator].to_sym)		
			if default_filter.has_key?(c_filter[:name].to_sym)
				display_name = default_filter[c_filter[:name].to_sym]
				display_name = display_name + " " + operator_suffix if operator_suffix.present? 
				value = ""
				if filter_dates.include?(c_filter[:name].to_sym)
					value = c_filter[:value] 
				else
					if c_filter[:value].is_a?(Array)
						c_filter[:value].each { |i| value =  c_filter[:value].collect{|i| i.eql?("-1") ? I18n.t('none') : fetch_equivalents(transform_fields[c_filter[:name].to_sym],i)}.join(",")}
					else
						value = fetch_equivalents(transform_fields[c_filter[:name].to_sym],c_filter[:value])
					end
				end
				tranformed_arr << {
					:name     => display_name,
					:operator => c_filter[:operator],
					:value	  => !value.present? || value.eql?("-1") ? I18n.t('none') : value,
					:is_date  => filter_dates.include?(c_filter[:name].to_sym) ? true : false	
				}
			else #Custom Filter
				field_obj= @custom_fields.find{|i| i.name == c_filter[:name]}	
				if field_obj.present?
					display_name = field_obj.label
					display_name = display_name + " " + operator_suffix if operator_suffix.present? 
					value = field_obj.field_type.eql?("custom_checkbox") ? I18n.t(CHECKBOX_OPTIONS_KEY_BY_TEXT[c_filter[:operator].to_sym]) : c_filter[:value]		
					tranformed_arr << {
						:name 	  	=> display_name,
						:operator	=> c_filter[:operator],
						:value	  	=> !value.present? || value.eql?("-1") ? I18n.t('none') : (value.is_a?(Array) ? value.map!{|i| i.eql?("-1") ? I18n.t('none') : i}.join(",") : value) ,
						:is_date  	=> field_obj.field_type.eql?("custom_date"),
						:nested_fields => value.present? && c_filter[:rule_type].present? ? fetch_nested_display_filter(field_obj,c_filter) :  {}
					}
				end
 

			end
		end
		tranformed_arr
	end

	def fetch_nested_display_filter field_obj,filter,nested_arr =[]
		nested_fields = module_nested_fields(field_obj)
		operator_suffix = Itil::CustomReports::Constants::ReportConstants.translate_opertator(filter[:operator].to_sym)		
		filter[:nested_rules].each do |nf|
			nested_obj = nested_fields.select{|i| i.name == nf[:name]}
			display_name = nested_obj.first.label
			nf[:operator] = "is" unless nf[:operator]#Handles for all old reports with nested filters as we haven't stored operator for them
			nested_operator_suffix = Itil::CustomReports::Constants::ReportConstants.translate_opertator(nf[:operator].to_sym)
			display_name = display_name + " " + nested_operator_suffix if nested_operator_suffix.present? 
			nested_arr << {
				:name 	  => display_name,
				:operator => nf[:operator],
				:value	  =>pick_val_display(nf)
				} if nested_obj.present? && nested_child_value_exists?(nf[:value])
		end
		nested_arr
	end

	def nested_child_value_exists? value
		value.present?
	end

	def module_nested_fields field_obj
		field_obj.nested_fields
	end

	def pick_val_display filter
		filter[:value].is_a?(Array) ? filter[:value].join(",") : filter[:value]
	end

	def fetch_from_local_db report_hash, result_set = []
		native_hits        		= Itil::CustomReports::ConstantFactory.get_native_hit_fields(module_type)
		custom_field_types 		= Itil::CustomReports::Constants::ReportConstants::ALLOWED_C_FIELDS_FOR_TABLE
		date_fields        	 	= Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
		eager_load_fields  		= Itil::CustomReports::ConstantFactory.get_eager_load_fields(module_type)
		post_fetch_transforms   = Itil::CustomReports::ConstantFactory.get_eager_post_transform_fields(module_type)
		item_ids = get_item_ids(report_hash)
		if item_ids.any?
			field_set = extract_field_hash(report_hash)
			perform_hits(field_set,item_ids) 
			@items.each do |item|
			record = {}
				field_hash.each do |field|
					name = field[:name].to_sym
					field_type = field[:field_type].to_sym
					if DEFAULT_NESTED_FIELDS.include?(field_type)
						record[name] = item[name]
						field[:nested_fields].each do |nf|
							nf.respond_to?(:symbolize_keys!) ? nf.symbolize_keys! : nf
							nested_col_name = nf[:name].to_sym
							record[nf[:name].to_sym] = item[nested_col_name]
						end
					elsif custom_field_types.include?(field_type)#Custom Fields
						name = table_group_by[:actual_name].to_sym if table_group_by.present? && table_group_by[:field_type].eql?(field[:field_type]) && table_group_by[:column_name].eql?(@custom_map[field[:name].to_sym])
						column_name = @custom_map[name]
						record[name] = column_name.present? ? item.custom_field.send(column_name) : nil
						case field_type
							when :nested_field
									field[:nested_fields].each do |nf|
										nf.respond_to?(:symbolize_keys!) ? nf.symbolize_keys! : nf
										nested_col_name = @custom_map[nf[:name].to_sym]
										record[nf[:name].to_sym] = nested_col_name.present? ? item.custom_field.send(nested_col_name) : nil
									end
							when :custom_date
								record[name] = formated_date(Time.parse("#{record[name]} UTC"),{:include_year=>true,:format => :short_day_with_time}) if field[:field_type].eql?("custom_date")	&& record[name].present?	
							when :custom_checkbox	
								record[name] = record[name] ? I18n.t('custom_reports.checkbox.selected') : I18n.t('custom_reports.checkbox.not_selected')
						end						
					else #Default Fields and Eager load fields
						if eager_load_fields.include?(name)
							rs_row = report_hash.find{|i| i[name] if i[:change_id].to_i == item.id}
							record[name] = rs_row.present? ? post_fetch_transforms.include?(name) ? fetch_equivalents(name,rs_row[name]) : rs_row[name] : nil
						else	
							name = table_group_by[:actual_name].to_sym if table_group_by.present? && table_group_by[:field_type].eql?(field[:field_type])
							value = native_hits[name].present? ? item.send(native_hits[name]) : nil			
							record[name] = fetch_equivalents(name,value,item) if !eager_load_fields.include?(name)
							record[name] = formated_date(Time.parse("#{record[name]} UTC"),{:include_year=>true,:format => :short_day_with_time}) if date_fields.include?(name) && record[name].present?
						end

					end
				end
				record[:human_display_label] = item.human_display_id
				result_set << record
			end
			
		end	
		table_group_by.present? ? group_by_format(result_set) : result_set
	end

	def group_by_format result_set,formatted_hash={},formatted_arr=[]
		group_by_name =  table_group_by[:actual_name].to_sym
		is_group_by_date = group_by_date_check
		result_set.each do |res|
			value = res[group_by_name]	
			obtained_value = is_group_by_date && value.present? ? formated_date(value,{:include_year=>true,:format => :short_day_with_week},false) : value
 			res.delete(group_by_name)		
			formatted_hash.has_key?(obtained_value) ? formatted_hash[obtained_value] << res : formatted_hash[obtained_value] = [res]
		end
		formatted_hash.each do |key,value_arr|
			formatted_arr << {
				group_by_name => key,
				:elements     => value_arr
			}
		end
		formatted_arr
	end

	def group_by_date_check
		field_type = table_group_by[:field_type].to_sym
		date_attributes = Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
		date_attributes.include?(field_type) || field_type.eql?(:custom_date)
	end

	def extract_field_hash report_hash, selected_custom= [],select_fields = [],inclusions = [],cache_fields = []
		native_hits 	   = Itil::CustomReports::ConstantFactory.get_native_hit_fields(module_type)
		associative_hits   = Itil::CustomReports::ConstantFactory.get_assoc_hit_fields(module_type)
		cache_hits 		   = Itil::CustomReports::ConstantFactory.get_cache_hit_fields(module_type)
		custom_field_types = Itil::CustomReports::Constants::ReportConstants::ALLOWED_C_FIELDS_FOR_TABLE
		field_hash.each do |field|
			name = field[:name].to_sym
			if custom_field_types.include?(field[:field_type].to_sym)
				inclusions << :custom_field
				current_field =  { :name => name, :field_type => field[:field_type].to_sym }
				DEFAULT_NESTED_FIELDS.include?(field[:field_type].to_sym) ? (select_fields << name) : (selected_custom << current_field)
				if field[:field_type].eql?("nested_field")
				   field[:nested_fields].each do |nf|
				   		selected_custom << {:name => nf[:name], :field_type => :nested_child} 
				   end
				elsif DEFAULT_NESTED_FIELDS.include?(field[:field_type].to_sym)
					field[:nested_fields].each do |nf|
				   		select_fields << (nf[:name] || nf["name"])
				   end
				end
			else #Default Fields / Redshift fields
				name = table_group_by[:actual_name].to_sym if table_group_by.present? && table_group_by[:field_type].eql?(field[:field_type])
				select_fields << native_hits[name] if native_hits[name].present?
				inclusions 	  << associative_hits[name]  if associative_hits[name].present?
				cache_fields  << name  if cache_hits.include?(name)
			end
		end
		{:native_hits => select_fields << :id , :assoc_hits => inclusions.uniq, :cache_hits => cache_fields, :custom_name_vs_type => selected_custom }
	end



end