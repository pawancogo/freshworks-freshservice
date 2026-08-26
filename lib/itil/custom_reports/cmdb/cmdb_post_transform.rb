module Itil::CustomReports::Cmdb::CmdbPostTransform

	include Itil::CustomReports::Constants::CmdbConstants
	include Cmdb::CmdbConstants

	#USAGE 1) Custom Report Show page - Display Filters
	#      2) Custom Reports Table Post Transform
	def fetch_equivalents key,value,ci_type_id=nil,item_obj=nil,roots_ref_id=nil
		case key.to_sym
		#DEFAULT FIELDS EQUIVALTENTS starts here
			when :default_ci_type,:general_ci_type
				value == "0" ?  I18n.t('custom_reports.cmdb.filter.all_assets') : @ci_types.find{|i| i.id==value.to_i}.try(:label)
			when :general_impact
				I18n.t(Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[value.to_i])
			when :general_used_by
				item_obj.present? ? item_obj.user.try(:name) : Account.current.users.find_by(id: value).try(:name)
			when :general_department
				item_obj.present? ? item_obj.department.try(:name) : Account.current.departments.find_by(id: value).try(:name)
			when :general_location
				item_obj.present? ? item_obj.location.try(:name) : Account.current.cmdb_locations.find_by(id: value).try(:name)
			when :general_managed_by,:general_audit_by
				Account.current.agents_from_cache.find{|i| i[:user_id] == value.to_i}.try(:name)
			when :general_author_type
				auth_type = AUTHOR_TYPE_BY_ACTUALS.keys.include?(value) ? AUTHOR_TYPE_BY_ACTUALS[value] : AUTHOR_TYPE_BY_KEY[value.to_i]
				I18n.t("custom_reports.cmdb.author_type.#{auth_type}")
			when :general_contract
				item_obj.present? ? item_obj.contract_items.collect { |i| i.contract.try(:name) }.compact.join(",") : Account.current.cmdb_contracts.find_by(id: value).try(:name)
		#LEVEL FIELD EQUIVALTENTS starts here
			when :default_product
				@product_map ? @product_map[value] : Account.current.itil_products.find_by(id: value).try(:name)
			when :default_vendor
				@vendor_map ? @vendor_map[value] : Account.current.itil_vendors.find_by(id: value).try(:name)
			when :default_installed_machine
				@installed_machine_map ? @installed_machine_map[value] : Account.current.config_items.find_by(id: value).try(:name)
			when :default_domain
				@domain_map ? @domain_map[value] : Account.current.domains.find_by(id: value).try(:name)
			when :default_asset_state
				@asset_state_map ? @asset_state_map[value.to_i] : Cmdb::CiTypeFieldValues.where(account_id: Account.current.id,state_id: value).first.try(:name)
			when :default_aws_account
				(roots_ref_id == CI_TYPES[:cloud]) ? (@aws_account_map ? @aws_account_map [value] : Account.current.cloud_services.find_by(id: value).try(:name)) : nil
			when :default_aws_region	
				Itil::AwsConstants::REGION_NAMES_BY_ID[value.to_i]
			when :default_product_acq_mode
				Itil::Product::MODE_NAMES_BY_KEY[value.to_i]
		#Custom fields
			when :custom_checkbox
				value.is_a?(TrueClass) || value.eql?("t") ? I18n.t('custom_reports.checkbox.selected') : I18n.t('custom_reports.checkbox.not_selected')
			when :custom_dropdown
				item_obj.present? ? item_obj.picklist_values.find_by(id: value).try(:value) : value
			else
				value
		end		
	end

	def fetch_from_local_db report_hash, result_set = []

		#vel -  instead setting/getting these constants from ConstantFactory, directly use it from Cmdb::CmdbConstants
		native_hits        		= Itil::CustomReports::ConstantFactory.get_native_hit_fields(module_type)
		associative_hits    	= Itil::CustomReports::ConstantFactory.get_assoc_hit_fields(module_type)
		date_fields        	 	= Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
		eager_load_fields  		= Itil::CustomReports::ConstantFactory.get_eager_load_fields(module_type)
		post_fetch_transforms   = Itil::CustomReports::ConstantFactory.get_eager_post_transform_fields(module_type)
		item_ids = get_item_ids(report_hash,:asset_id)
		if item_ids.any?
			field_set = extract_field_hash
			perform_hits(report_hash,field_set,item_ids) 
			@items.each do |item|
			record = {}
				field_hash.each do |field|
					name = field[:name].to_sym
					field_type = field[:field_type].to_sym		
					if native_hits.include?(name)
						value = item.send(name) 
						record[name] =   fetch_equivalents(field_type,value,nil,item) 
					elsif associative_hits.include?(name)
						record[name] =   fetch_equivalents(field_type,value,nil,item) 
					elsif eager_load_fields.include?(name)
						report_row = report_hash.find{|i| i[:asset_id].to_i == item.id} 
						if report_row.present? && report_row.has_key?(name)
							value = report_row[name]  
							record[name] = [:product_id,:vendor_id,:product_acq_mode].include?(name) && value ? fetch_equivalents(field_type,value.to_i,nil,item) : value
						end
					else #Level Objects
						level_no = field[:level]
						name = table_group_by[:actual_name].to_sym if table_group_by.present? && table_group_by[:field_type].eql?(field[:field_type]) && table_group_by[:column_name].eql?(field[:column_name]) && table_group_by[:level].eql?(field[:level])
						if @level_items.has_key?(level_no) 
							level_obj = @level_items[level_no].find{|i| i.config_item_id == item.id }
							if level_obj 
								value = level_obj.send(field[:column_name].to_sym)
								record[name] = (LEVEL_FIELD_PICKERS.include?(field_type) && value) || field[:field_type].eql?("custom_checkbox") ? fetch_equivalents(field_type,value,item.ci_type_id,level_obj,item.roots_ref_id) : value
								
								if field[:field_type].eql?("nested_field")
									field[:nested_fields].each do |nf| 
										nf = nf.symbolize_keys
										record[nf[:name].to_sym] = level_obj.send(nf[:column_name].to_sym) 
									end
								end
							end
						end
					end
					record[name] = formated_date(Time.parse("#{record[name]} UTC"),{:include_year=>true,:format => :short_day_with_time}) if record[name].present? && (DATE_FILTERS.include?(field_type) || field_type.eql?(:custom_date)) 
				end
				record[:human_display_label] = item.human_display_id
				result_set << record
			end
		end
		table_group_by.present? ? group_by_format(result_set) : result_set
	end

	def get_item_ids report_hash,column_name, item_ids = []
		report_hash.each {|record| item_ids << record[column_name] }
		item_ids
	end

	def extract_field_hash select_fields =[],inclusions = [],cache_fields = [],level_fields = {},level_pickers = {},add_display_id=true
		
        #vel - try to persist these details and use it.
        #vel -  instead setting/getting these constants from ConstantFactory, directly use it from Cmdb::CmdbConstants
		native_hits 	    = Itil::CustomReports::ConstantFactory.get_native_hit_fields(module_type)
		associative_hits    = Itil::CustomReports::ConstantFactory.get_assoc_hit_fields(module_type)
		cache_hits 		    = Itil::CustomReports::ConstantFactory.get_cache_hit_fields(module_type)
		default_field_types = FILTER_BY_LABEL.values.map(&:to_sym)
		field_hash.each do |field|
			field[:name] = "asset_tag" if field[:field_type].eql?("default_asset_tag")
			name = field[:name].to_sym
			add_display_id = false if name.eql?(:display_id)
			field_type = field[:field_type].to_sym
			if default_field_types.include?(field_type) #Default Fields / Redshift fields
				select_fields << native_hits[name] if native_hits[name].present?
				inclusions 	  << associative_hits[name]  if associative_hits[name].present?
				cache_fields  << name  if cache_hits.include?(name)
				level_pickers[field_type] = [CI_TYPES[:hardware],CI_TYPES[:software],CI_TYPES[:consumable]] if LEVEL_FIELD_PICKERS.include?(field_type)
			elsif field.has_key?(:ci_type_id) 	 #Level Fields	
				level_no = field[:level]
				level_fields.has_key?(level_no) ? level_fields[level_no] << field[:column_name] : level_fields[level_no] = [:config_item_id] << field[:column_name]

				if field[:field_type].eql?("nested_field")
					field[:nested_fields].each do |nf|
						nf = nf.symbolize_keys
						level_fields[level_no] << nf[:column_name]
					end
				end

				#Handling Level Field Pickers
				if LEVEL_FIELD_PICKERS.include?(field_type)
					ref_id = @ci_types.find{|i| i.id==field[:ci_type_id]}.try(:ref_id)
				    if PICKABLE_ROOTS_REF_IDS.include? CI_TYPES_ID_VS_LABEL[ref_id] 
				     	level_pickers.has_key?(field_type) ? level_pickers[field_type] << ref_id : level_pickers[field_type] = [ref_id]
					end
				end
			end
		end
		
		if add_display_id
			field_hash << {:name=>"display_id", :label=>"Config Item ID",:field_type=>"general_display_id"} 
			select_fields << :display_id 
		end

		level_fields[0] << :roots_ref_id if level_fields[0].present?
		{:native_hits => select_fields.push(:id,:ci_type_id,:name,:roots_ref_id), :assoc_hits => inclusions.uniq, :cache_hits => cache_fields, 
		 :level_field_hits => level_fields,:level_pickers => level_pickers }
	end
    
	def perform_hits report_hash,field_set,item_ids,group_ids = [],agent_ids = [],probe_ids=[]
		field_set[:native_hits] << :author_type if field_set[:native_hits].include?(:author_id) 
		@items = Account.current.config_items.visible.where(id: item_ids).select(field_set[:native_hits].join(",")).includes(field_set[:assoc_hits]).order(Arel.sql("field(id,#{item_ids.join(',')})"))
		if @items[0]
			field_set[:cache_hits].each do |field|
				case field
					when :agent_id
						@items.each{|item| agent_ids << item.send(field)}
					when :author_id
						@items.each do |item|
							if item.author_type.eql?("User")
								agent_ids << item.author_id
							elsif item.author_type.eql?("Itil::Probe")
								probe_ids << item.author_id
							end
								
						end
						agent_ids = agent_ids.uniq.compact
				end				
				@agent_map = mapped_agent_hash(agent_ids) if agent_ids.present?
			end

		@level_items = {}
			field_set[:level_field_hits].each do |level_no,fields|
				level_cls_name =  "Cmdb::CiLevel_#{level_no}Field".constantize 
				level_objs = level_cls_name.where(account_id: Account.current.id,config_item_id: item_ids).select(fields.join(","))
				@level_items[level_no] = level_objs if level_objs.present?
			end
		perform_level_pickers_hit(report_hash,field_set[:level_pickers]) if field_set[:level_pickers] && @level_items
		end
	end

	def perform_level_pickers_hit report_hash,level_pickers
		level_pickers.each do |fieldtype,ref_ids|
				if LEVEL_0_FIELD_PICKERS.include?(fieldtype)
					column_name = LEVEL_PICKERS_BY_COL_NAME[fieldtype]
					if [:default_product,:default_vendor].include?(fieldtype)
						name = fieldtype.eql?(:default_product) ? :product_id : fieldtype.eql?(:default_vendor) ? :vendor_id : nil
						picker_ids = get_item_ids(report_hash,name).uniq.compact
					elsif @level_items[0].present?
						picker_ids = @level_items[0].collect{|i| i.send(column_name) if ref_ids.include?(i.roots_ref_id)}.uniq.compact					
					end

					if picker_ids.present?	
						case fieldtype
								when :default_product
									@product_map = mapped_product_hash(picker_ids)
								when :default_vendor
									@vendor_map = mapped_vendor_hash(picker_ids)
								when :default_installed_machine
									@installed_machine_map = mapped_installed_machine_hash(picker_ids)
								when :default_domain
									@domain_map = mapped_domain_hash(picker_ids)
								when :default_asset_state	
									@asset_state_map = mapped_asset_sate_hash(picker_ids)
						end
					end
				elsif LEVEL_1_FIELD_PICKERS.include?(fieldtype) && @level_items[1].present?
					column_name = LEVEL_PICKERS_BY_COL_NAME[fieldtype]
					if fieldtype.eql?(:default_aws_account) #To discuss and remove this check - Ramya
						picker_ids = []
						@level_items[1].each do |i| 
							ci_item = @items.find{|ci| ci.id == i.config_item_id}
							picker_ids << i.send(column_name) if ci_item && ref_ids.include?(ci_item.roots_ref_id)
						end
						picker_ids = picker_ids.uniq.compact
						@aws_account_map = mapped_aws_account_hash if picker_ids.present?
					end
				end
		end
	end


	def mapped_installed_machine_hash picker_ids
		Hash[ActiveRecord::Base.execute("select id,name from cmdb_config_items  where account_id = ?  and id in (?) ", Account.current.id, picker_ids) .collect{|item| item}]
	end

	def mapped_domain_hash picker_ids
		Hash[ActiveRecord::Base.execute("select id,name from itil_domains  where account_id = ?  and id in (?) and domain_source = ?", Account.current.id, picker_ids, Itil::Domain::DOMAIN_SOURCE[:adsync]) .collect{|item| item}]
	end

	def mapped_asset_sate_hash picker_ids
		Hash[ActiveRecord::Base.execute("select state_id,name from cmdb_ci_type_field_values  where account_id = ?  and state_id in (?) ", Account.current.id, picker_ids) .collect{|item| item}]
	end

	def mapped_aws_account_hash picker_ids
		Hash[ActiveRecord::Base.connection.execute("select id,name from cloud_services  where account_id = ?  and id in (?) ", Account.current.id, picker_ids) .collect{|item| item}]
	end

	#Chart Specific Methods - START
	def get_chart_readable_report group_by_name,data_series
		group_by_attr   =  group_by_name.to_sym
		date_columns 	=  Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
		data_series.each do |item| 
			if item[:name].eql?("-1") 
				item[:name] = I18n.t('custom_reports.others')
			elsif item.has_key?(:nameless)
				item[:name] = I18n.t("none")
				item.delete(:nameless)
			else
				attr_name = item[:name]
				if attr_name.present?
					if FILTER_BY_LABEL.has_key?(group_by_attr)
						item[:name] = fetch_equivalents(FILTER_BY_LABEL[group_by_attr],attr_name)
					elsif LEVEL_IN_CORE_LABEL.has_key?(group_by_attr)
						item[:name] = fetch_equivalents(LEVEL_IN_CORE_LABEL[group_by_attr],attr_name)
					else
						req_hash = @custom_var[:group_by]
						#Hack - Changing the field type for default level field dropdown values to fetch the equivalents properly 
						#Instead of having many fieldtype checks, check the domtype and send as custom_dropdown fieldtype
						fieldtype = req_hash.dom_type.eql?("dropdown") && LEVEL_FIELD_PICKERS.exclude?(req_hash.field_type.to_sym) ? "custom_dropdown" : req_hash.field_type
						item[:name]  = fetch_equivalents(fieldtype,attr_name,nil,req_hash) 
					end
				end
			end
		end
		data_series
	end
	#Chart Specific Methods - END


end
