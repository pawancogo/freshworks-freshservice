module Itil::CustomReports::PostTransform
	private
    
    EXPORT_TYPES_DATE_FORMAT = ["csv","xls"]

	def get_readable_report report_hash, result_arr = []
		custom_fields_hash = get_custom_fields_name_vs_col_name
		get_record_values report_hash
		date_columns	= Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
		default_fields  = Itil::CustomReports::ConstantFactory.get_native_fields_by_etl_fields(module_type)

 		report_hash.each do |record|
 			per_record = {}
 			record.each do |key,value|
 				if default_fields.has_key?(key) 
 					transformed_key = default_fields[key]
 					per_record[transformed_key] = fetch_equivalents(transformed_key,value)
 					per_record[transformed_key] = formated_date(Time.parse("#{value} UTC"),{:include_year=>true,:format => :short_day_with_time}) if date_columns.include?(key) && value.present?
 				 
 				elsif custom_fields_hash.has_key?(key) # Custom Field Transformation
 					transformed_key = custom_fields_hash[key] 
 				 	per_record[transformed_key.to_sym] = value
 				 		if value.present?
 				 			if key =~ /^string_ch/
 				 				per_record[transformed_key.to_sym] = @picklist_hash[key]  if @picklist_hash.has_key?(key)
 				 			elsif key =~/^boolean_ch/				 			
 				 				per_record[transformed_key.to_sym] = value.eql?("t") ? "True" : "False"
 				 			elsif key =~ /^datetime_ch/
 				 				per_record[transformed_key.to_sym] = formated_date(Time.parse("#{value} UTC"),{:include_year=>true,:format => :short_day_with_time}) 
 				 			end
 				 		end
 				end
 			end
 			local_hits = table_columns[:local_hits]
 			module_type_id = "#{module_type}_id"
 			local_hit_hash = form_local_hit_hash(local_hits,record[module_type_id.to_sym].to_i) if local_hits.present?
 			per_record.merge!(local_hit_hash) if local_hit_hash.present?

 			result_arr << per_record
 		end # End of report_hash loop
 		result_arr
 	end
 		
 	def get_chart_readable_report group_by_name,data_series, attr_map = {}
 		group_by_attr   =  group_by_name.to_sym
 		date_columns 	=  Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
 		default_fields  =  Itil::CustomReports::ConstantFactory.get_native_fields_by_etl_fields(module_type)
 		
		data_series.delete_if do |item| 
			flag = false
			if item[:name].eql?("-1")
				item[:name] = I18n.t('custom_reports.others')
			elsif item.has_key?(:nameless)
				item[:name] = I18n.t("none")
				item.delete(:nameless)
			else
				attr_name = item[:name]
				if attr_name.present?
					if default_fields.has_key?(group_by_attr)
						attr_value = fetch_equivalents(default_fields[group_by_attr],attr_name)
						color_param = fetch_item_color(attr_value)
						item[:color] = color_param if color_param
						attr_map[attr_value.downcase] = attr_name.to_i  if attr_value.present? and !date_columns.include?(group_by_attr)
					else #Custom Fields
						column_hash = @custom_var.values.find{|i| i[:column_name].to_sym.eql?(group_by_attr)}
						column_name = column_hash.present? ? column_hash[:column_name] : nil
						if column_name =~ /^string_ch/
							picklist_hash = mapped_custom_hash({group_by_attr => attr_name.to_i})
							attr_value = picklist_hash[group_by_attr]
							attr_map[attr_value.downcase] = attr_name.to_i  if attr_value.present?
						elsif column_name =~ /^datetime_ch/
							attr_value = Time.zone.parse(attr_name).strftime("%d.%b")
						elsif column_name =~ /^boolean_ch/
							attr_value = attr_name.eql?("t") ? I18n.t('custom_reports.checkbox.selected') : I18n.t('custom_reports.checkbox.not_selected')
						end
					end
					attr_value.present? ? item[:name] = attr_value : flag = true
				end
			end
			flag
		end
		data_series
 	end

 	#Hitting native DB for Subject and Description
 	def form_local_hit_hash local_hit_fields,item_id, local_hash = {}
 		local_hit_fields.each do |field|
 			local_hit_result = @local_map.find{|i| i[0] == item_id }
 			if local_hit_result.present? #Temp Hack. Can be optimized - Ramya
 				case field
 					when :subject
	 						local_hash[field] = local_hit_result[1]
	 				when :description
	 						local_hash[field] = local_hit_result[2]
 				end
 			else
 				local_hash[field] = ""
 			end
 		end
 		local_hash
 	end
    
	def get_record_values report_hash, agent_ids=[], group_ids=[], requester_ids=[], status_ids = [],item_ids = [], custom_fields={}
	    report_hash.each do |record|
	    	record.each do |key,value|
	    		if value.present?
			      	case key
			      	  when "#{module_type}_id".to_sym
			      		item_ids << value	
			          when :owner_id
			            agent_ids << value 
			          when :group_id
			            group_ids << value
			          when :requester_id
			            requester_ids << value
			          when :status
			            status_ids << value
			          else 
			          	custom_fields[key] = value.to_i if key =~ /^string_ch/ 
			      	end
		      	end
	      	end
	    end
	 		
	    @agent_map = mapped_agent_hash agent_ids.uniq.map!(&:to_i) if agent_ids.any?
	    @group_map = mapped_group_hash group_ids.uniq.map!(&:to_i) if group_ids.any? 
	    @requester_map = Hash[*mapped_requester_hash(requester_ids.uniq.map!(&:to_i)).flatten] if requester_ids.any?
	    @status_map = mapped_status_hash if status_ids.any?
	    @local_map = mapped_local_hits item_ids.uniq.map!(&:to_i) if defined? table_columns and table_columns[:local_hits].any? and item_ids.any?
	   	@picklist_hash =  (mapped_custom_hash custom_fields).symbolize_keys! if custom_fields.present?
 	end

 	def mapped_custom_hash to_pick_fields
 		picklist_obj = Itil::CustomReports::Transform::ItilCustomField.new(custom_fields,to_pick_fields,module_type,{reverse:true }) 
 		picklist_obj.transform
 	end

 	def mapped_local_hits item_ids
 		#Temp Hack. Can be optimized - Ramya
 		table_1 = "itil_#{module_type.pluralize}"
 		table_2 = "itil_#{module_type}_bodies"
    ActiveRecord::Base.execute("select t1.id , t1.subject, t2.description from #{table_1} t1 inner join #{table_2} t2 on t1.account_id = t2.account_id and t1.id = t2.#{module_type}_id where t1.id in (?)", item_ids)
 	end

 	 def mapped_agent_hash agent_id, agent_hash =[]
 	 	if agent_id.is_a?(Array) 
 	 		selected_ids = agent_id.map(&:to_i)
 	 		agent_arr=[]
 	 		Account.current.agents_from_cache.each do |agent|
				agent_arr << [agent.user_id,agent.name] if selected_ids.include?(agent.user_id) 
			end
			Hash[*agent_arr.flatten]
 	 	else
 	 		item = Account.current.agents_from_cache.find{|i| i.user_id == agent_id.to_i}
 	 		item ? {item.user_id => item.name} : {}
		end
	end

	def mapped_group_hash  group_id, result=[]
		if group_id.is_a?(Array) 
			selected_ids = group_id.map(&:to_i)
			group_arr = []
			Account.current.groups_from_cache.each do |group|
				group_arr << [group.id, group.name] if selected_ids.include?(group.id) 
			end
			Hash[*group_arr.flatten]
		else
			
			item = Account.current.groups_from_cache.find{|i| i.id == group_id.to_i}
			item ? {item.id => item.name} : {}
		end
	end

	def mapped_department_hash  dept_id, result=[]
		if dept_id.is_a?(Array) 
			dept_arr = ActiveRecord::Base.execute("select id,name from itil_departments where account_id = ? and id in (?) ", Account.current.id,dept_id).collect{|item| item}
			Hash[*dept_arr.flatten]
		else
			item = Account.current.departments.find_by(id: dept_id)
			item ? {item.id => item.name} : {}
		end
	end

	
	def mapped_status_hash 
		module_type.eql?("ticket") ?  Account.current.ticket_status_values_from_cache.collect{|s| [s.status_id,CGI.unescapeHTML(s.name)]}.to_h 
		: Hash[*Itil::Status.itil_status_names_from_cache(Account.current, module_type).flatten]
	end

	def mapped_requester_hash requester_ids
	    ActiveRecord::Base.execute("select id,name,string_uc02 from users where account_id = ? and id in (?) ", Account.current.id, requester_ids).collect { |i| [i[0],"#{i[1]} #{i[2]}".strip] }	
	end

	def mapped_location_hash location_ids
		ActiveRecord::Base.execute("select id,name from cmdb_locations where account_id = ? and id in (?) ", Account.current.id,location_ids).collect{|item| item}.to_h
	end
	
	def mapped_service_item_hash(item_ids = [])
		Account.current.catalog_items.where(id: item_ids).collect {|i| [i.id,i.name]}.to_h
	end
	
	def mapped_service_category_hash(category_ids = [])
		Account.current.catalog_categories.where(id: category_ids).collect {|i| [i.id,i.name]}.to_h
	end

	def mapped_problem_hash problem_ids
		ActiveRecord::Base.execute("select id,display_id from itil_problems where account_id = ? and id in (?) ", Account.current.id,problem_ids).collect{|item| item}.to_h
	end

	def mapped_change_hash change_ids
		ActiveRecord::Base.execute("select id,display_id from itil_changes where account_id = ? and id in (?) ", Account.current.id,change_ids).collect{|item| item}.to_h
	end

	def mapped_survey_result_hash
		Survey.survey_names.to_h
	end

	def mapped_requester_name_email_hash requester_ids,field_set
    	result = ActiveRecord::Base.execute("select id,name,email,string_uc02 from users where account_id = ? and id in (?) ", Account.current.id, requester_ids)
    	if field_set.include?(:req_email)
      		@properties_map[:requester_email_map] = {}
      		result.each{|i| @properties_map[:requester_email_map][i[0]] = i[2] }
   		 end
    	if [:requester_id,:requested_for] &  field_set
      		@properties_map[:requester_map] = {}
      		result.each{|i| @properties_map[:requester_map][i[0]] = "#{i[1]} #{i[3]}".strip  }
    	end
  	end


	def formated_date(date_time, options={},apply_tz=true)
      default_options = {
        :format => :short_day_with_time,
        :include_year => false,
        :translate => true
      }
      if EXPORT_TYPES_DATE_FORMAT.include?(@current_export_format)
        time_format = "%F %T"
      else
        options = default_options.merge(options)
        time_format = Account.current.date_type(options[:format])
        unless options[:include_year]
          time_format = time_format.gsub(/,\s.\b[%Yy]\b/, "") if (date_time.year == Time.now.year)
        end
      end
      if date_time.class.eql?(String)
      	translated = [:abbr_month_names, :abbr_day_names].map do |key|
            I18n.t(key, :scope => :date)
        end.flatten.compact
        original = (Date::ABBR_MONTHNAMES + Date::ABBR_DAYNAMES).compact
        translated.each_with_index { |name, i| date_time.gsub!(/\b#{name}\b/, original[i]) }
      end
      date_time =  apply_tz ? Time.zone.parse(date_time.to_s) : Time.parse(date_time.to_s)
      final_date = options[:translate] ?  (I18n.l date_time , :format => time_format) : (date_time.strftime(time_format)) 
  	end

  	def get_item_ids report_hash, item_ids = []
		report_hash.each {|record| item_ids << record["#{module_type}_id".to_sym] }
		item_ids
	end

	def mapped_product_hash picker_ids
		Hash[ActiveRecord::Base.execute("select id,name from itil_products where account_id = ?  and id in (?) ", Account.current.id, picker_ids.uniq) .collect{|item| item}]
	end

	def mapped_vendor_hash picker_ids
		Hash[ActiveRecord::Base.execute("select id,name from itil_vendors where account_id = ?  and id in (?) ", Account.current.id, picker_ids.uniq) .collect{|item| item}]
	end

end