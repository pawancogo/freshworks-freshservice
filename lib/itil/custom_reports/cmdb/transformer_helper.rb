module Itil::CustomReports::Cmdb::TransformerHelper

	include Itil::CustomReports::Constants::ReportConstants
	include Cmdb::CmdbConstants


	#NOTE: Transformation for Default filters only done.
    # Level filters already contains column name in it. Hence, transformation not required.
	

    #vel - need to check query result with & without children ci_type id's condition
	def transform_filter levels=[],max_level_ci_type = nil
		remove_default_date_filter
		filter_hash.each do |filter|
			if DATE_OPERATORS.has_key?(filter[:operator].to_sym)						
				date_hash = fetch_date_range(filter)
				filter[:start_date] = date_hash[:start_date]
				filter[:end_date] 	= date_hash[:end_date]
			end
		
			if default_field_types.include?(filter[:fieldtype]) || filter[:fieldtype].eql?("default_ci_type")
				# Adding CI Type Filter to Query Params 
				if filter[:fieldtype].eql?("default_ci_type")
					ci_type = @ci_types.find{|i| i.id == filter[:value].to_i}
					query_param[:request_params][:max_level_subtree_ids] =  ci_type.subtree_ids.join(",") if ci_type
					query_param[:request_params][:ci_type_filter] = filter 
				end

				if filter[:fieldtype].eql?("general_location")
					filter[:value] = get_child_locations filter[:value]
					if filter[:operator].eql?("is")
						filter[:operator] = "in" 
					elsif filter[:operator].eql?("is_not")
						filter[:operator] = "not_in" 
					end
				end
				
				filter[:name] = filter_to_etl_map[filter[:name].to_sym] 
			elsif filter.has_key?(:ci_type_id) 	 #Level Fields	
				ci_type = @ci_types.find{|i| i.id == filter[:ci_type_id].to_i}
				if ci_type		
					levels << filter[:level].to_i if levels.exclude?(filter[:level])
					max_level_ci_type = ci_type if levels.max == filter[:level]
					filter[:name] = filter[:column_name]
					if filter[:fieldtype].eql?("nested_field")
							filter[:value] = "" if filter[:value].eql?("0")
							filter[:nested_rules].each do |nr| 
								nr[:name] = nr[:column_name] 
								nr[:value] = "" if nr[:value].eql?("0")
							end
					end
				end
			end
		end
		query_param[:request_params][:ci_field_levels] = levels # Adding ci_field_levels to Query Params to help join redshift tables
		# query_param[:request_params][:max_level_subtree_ids] = max_level_ci_type ?  max_level_ci_type.subtree_ids.join(",") : query_param[:request_params][:ci_type_filter].subtree_ids.join(",")
		
		filter_hash.delete(query_param[:request_params][:ci_type_filter])  # Removing Ci Type Filter for All Assets	
		filter_hash
	end

	def get_child_locations country_list
		return country_list if country_list=="-1"
		country_list = Array(country_list) if country_list.is_a? String
		locations = []
		country_list.each do |country|
			locations << country
			if country != "-1"
				child_locations = Cmdb::Location.find(country.to_i).descendant_ids
				child_locations.map!(&:to_s)
				locations += child_locations
			end
		end
		locations.uniq!
		locations #had to do this since uniq! returns nil when there is no duplicate.
	end
		

	def get_default_date_filter
		default_date = filter_hash.find{|i| i[:fieldtype] == "default_report_date"}
		if default_date.has_key?(:ci_type_id)
			ci_type =  @ci_types.find{|i| i.id == default_date[:ci_type_id].to_i}
			default_date[:name] = default_date[:column_name]
			fetch_date_range(default_date).merge!(default_date).merge!({:root_ref_id => ci_type.try(:ref_id)})
		else
			fetch_date_range(default_date).merge!(default_date)
		end
	end


	def grab_action_date date_hash
		action_date = "ingest_date"
		if date_hash.has_key?(:ci_type_id)
			future_dates = Itil::CustomReports::Constants::CmdbConstants::FUTURE_DATES
			future_dates.each do |item|
				action_date = "l#{date_hash[:level]}_#{date_hash[:column_name]}" if CI_TYPES_ID_VS_LABEL[date_hash[:root_ref_id]] == item[0] && date_hash[:level].to_i == item[1] && date_hash[:column_name].to_sym == item[2]
			end
		end
		action_date
	end

end
