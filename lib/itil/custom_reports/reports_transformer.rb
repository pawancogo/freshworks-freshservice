class Itil::CustomReports::ReportsTransformer
	
	include Itil::CustomReports::Utils::LabelTransformer
	include Itil::CustomReports::Constants::ReportConstants
	include Itil::CustomReports::PostTransform

	attr_reader :module_type,:start_date,:end_date,:custom_fields,:action_date
	attr_accessor :filter_hash

	def initialize(args)
		@module_type = args[:module_type]
		@filter_hash = args[:request_params][:selected_filters]

		default_date_hash   = get_default_date_filter
		@start_date  		= default_date_hash[:start_date]
		@end_date			= default_date_hash[:end_date]
		@custom_fields 		= Account.current.send("#{module_type}_fields_from_cache") if FIELDS_CACHED_MODULES.include?(module_type.to_sym)
		@action_date        = grab_action_date(default_date_hash.symbolize_keys!)

		args[:request_params][:default_date]  	   = default_date_hash[:default_date] # Call by reference adds to stateless request
		args[:request_params][:action_date]		   = action_date
		args[:request_params][:start_date]    	   = start_date
		args[:request_params][:end_date]      	   = end_date
		args[:request_params][:def_date_filter]    = default_date_hash
	end

	def validate_request
		 self.respond_to?(:validate_filters) ? validate_filters : true
	end

	def grab_action_date date_hash
		Itil::CustomReports::ConstantFactory.get_future_date_fields(module_type).include?(date_hash[:default_date].to_sym) ? date_hash[:default_date] : "ingest_date"
	end

	def remove_default_date_filter
		default_filter = filter_hash.find{|i| i[:fieldtype].eql?("default_report_date") || i["fieldtype"].eql?("default_report_date") }
		filter_hash.delete(default_filter) if (action_date.eql?("ingest_date") or default_filter[:value].to_i.eql?(7))
	end

	def transform_filter
		default_filter =  Itil::CustomReports::ConstantFactory.get_native_filter_by_etl_fields(module_type)
		pickable_set = get_filter_pickable_set
		remove_default_date_filter
		#vel - i guess, the same peice of code is available in other places, if so, lets make it as method - To be taken later
		filter_hash.each do |filter|
				#Is it better to be checked with field type ? - Need to check - Ramya
				if default_filter.has_key?(filter[:name].to_sym) # Default filters
					filter[:name] = default_filter[filter[:name].to_sym].to_s  
					if DATE_OPERATORS.has_key?(filter[:operator].to_sym)						
						date_hash = fetch_date_range(filter)
						filter[:start_date] = date_hash[:start_date]
						filter[:end_date] 	= date_hash[:end_date]
					end
				elsif filter[:fieldtype] and ALLOWED_C_FIELDS_FOR_FILTER.include?(filter[:fieldtype].to_sym)
					field_obj= custom_fields.find{|i| i.field_type == filter[:fieldtype] && i.name==filter[:name]}
					if field_obj				
						case filter[:fieldtype]
							when "custom_dropdown"
								filter[:value] = get_pickable_id(pickable_set,filter)
							when "nested_field", "default_category"		
								filter[:value] = get_pickable_id(pickable_set,filter)
								nested_fields = field_obj.nested_fields
								filter[:nested_rules].each do |nf|
									nf_object = nested_fields.select{|i| i.name == nf[:name]}.try(:first)
									nf[:value] = get_pickable_id(pickable_set,nf) if nf_object.present?	
									nf[:name] = (nf_object.column_name || nf[:column_name])	
									nf[:operator] = "is" unless nf[:operator] #Handles for all old reports with nested filters as we haven't stored operator for them	          
								end
							when "custom_date"
								date_hash = fetch_date_range(filter)
								filter[:start_date] = date_hash[:start_date]
								filter[:end_date] 	= date_hash[:end_date]
						end  # End of switch case
						# Custom check box case is handled here
						filter[:name] = (category_field?field_obj) ? field_obj.name : field_obj.column_name  # To change name only after value is changed
					end # End of field_obj  if
				end
		end
	end
	
	def get_pickable_id pickable_set,filter,result=nil
		if filter[:value].is_a?(Array)
			pick_arr = []
			filter[:value].each do |val|
				if val.eql?("-1")
					pick_arr << "-1" #Handling none case for Dropdown
				else
					if pickable_set.present?
						matched_picklist = pickable_set.find{|i| i[:name]==filter[:name] && i[:pickable_value]==val}
						pick_arr << matched_picklist[:pickable_id].to_s if matched_picklist.present?
					end
				end
			end
			result = pick_arr
		else
			if pickable_set.present?
				matched_picklist = pickable_set.find{|i| i[:name]==filter[:name] && i[:pickable_value]==filter[:value]}
				result = matched_picklist[:pickable_id] if matched_picklist.present?
			end
		end
		return result.present? ? result : filter[:value]
	end


	def get_filter_pickable_set
		to_pick_fields = []
		filter_hash.each do |filter| 
			if ["custom_dropdown","nested_field","default_category"].include?(filter[:fieldtype])
				if filter[:value].is_a?(Array)
					filter[:value].each{|val| to_pick_fields << {:name => filter[:name], :pickable_value => val } if val.present? && !val.eql?("-1")}
				else
					to_pick_fields << {:name => filter[:name], :pickable_value => filter[:value] } 	 if filter[:value].present? && !filter[:value].eql?("-1")
				end
				if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?filter[:fieldtype]
					filter[:nested_rules].each do |nf| 
						if nf[:value].is_a?(Array)
							nf[:value].each{|val| to_pick_fields << {:name => nf[:name], :pickable_value => val } if val.present? && !val.eql?("-1")}
						else
							to_pick_fields << {:name => nf[:name], :pickable_value => nf[:value] } if nf[:value].present? && !nf[:value].eql?("-1") 
						end
					end
			
				end
		
			end
		end
		if to_pick_fields.present?
			picklist_obj = Itil::CustomReports::Transform::ItilCustomField.new(custom_fields,to_pick_fields,module_type,{field_name_as_key: true})
			picklist_obj.transform
		end
	end

	def get_default_date_filter
		default_date = filter_hash.find{|i| i[:fieldtype] == "default_report_date"}
		fetch_date_range(default_date).merge!(default_date)
	end
	
	
    #vel - put this method in reports helper class
	def fetch_date_range date_filter
		if date_filter.present?
			case DATE_OPERATORS.key(date_filter[:operator])
				when :time_period
						case DEFAULT_TIME_PERIOD_BY_KEY.key(date_filter[:value].to_i)
								when :last_7_days
									end_date   = Time.zone.now.end_of_day.utc          
									start_date = (end_date - 7.days)
								when :last_30_days 
									end_date   = Time.zone.now.end_of_day.utc        
									start_date = (end_date - 30.days)
								when :last_90_days 
									end_date   = Time.zone.now.end_of_day.utc	          
									start_date = (end_date - 90.days)
								when :next_7_days
									start_date = Time.zone.now.beginning_of_day.utc
									end_date   = (start_date + 7.days)
								when :next_30_days
									start_date = Time.zone.now.beginning_of_day.utc
									end_date   = (start_date + 30.days)
								when :next_90_days
									start_date = Time.zone.now.beginning_of_day.utc
									end_date   = (start_date + 90.days)
								when :any_time #To change after discussion
									start_date = nil 
									end_date   = nil 
									
						end
						start_date = start_date.to_fs(:db) if start_date.present?
						end_date   = end_date.to_fs(:db) if end_date.present?
				when :date_range
						date_arr    = date_filter[:value].split(" - ")
						start_date  = date_arr[0]
						end_date 	= date_arr[1]
				when :greater_date
						start_date = date_filter[:value]
						end_date   = nil
				when :lesser_date
						start_date = nil
						end_date   = date_filter[:value]
				when :timer_text
						formula    = TIMER_TYPES_ID_BY_FORMULA[date_filter[:timer_type].to_i]
						start_date = Time.now.utc.to_fs(:db)
						end_date   = (Time.now.utc + eval("#{date_filter[:value]}.#{formula}")).to_fs(:db)
				when :on_date
						day         = Time.zone.parse(date_filter[:value].concat('UTC'))
						start_date  = day.beginning_of_day.to_fs(:db)
						end_date    = day.end_of_day.to_fs(:db) 
			end
		end   
		{:default_date => date_filter[:name], :start_date => start_date, :end_date => end_date}
	end

end