module Catalog::V1Methods
private
  def convert_to_db_format json_data
	  (ActiveSupport::JSON.decode json_data).inject([]) do |arr,data|
	  	data.symbolize_keys!
	  	hsh = {}
  		unless data[:custom] == false
  			hsh[:type] = col_type data[:type]
  			hsh[:label] = data[:label]
  			hsh[:field_type] = (db_field_type data[:type], data[:field_options]["dependent"]).to_s
  			hsh[:required] = data[:required]
  			hsh[:visible_in_portal] = data[:field_options]["visible_in_portal"]
  			hsh[:id] = data[:id] 
  			hsh[:choices] = case hsh[:field_type] 
  			when "custom_dropdown".freeze
  				data[:choices].inject([]) {|arr,choice|  arr << [ choice["value"], choice["value"] ] unless choice["_destroy"] == true ; arr}
  			when "nested_field".freeze
  				nested_choices data
  			else
  				[].freeze
  			end

  			hsh[:levels] = []
  			if hsh[:field_type] == "nested_field".freeze
  				add_nested_levels data[:fields].first,hsh
  			end
  			hsh[:action] = data[:action]
  			hsh[:date_only] = data[:field_options]["date_only"].to_bool if (hsh[:field_type] == "custom_date".freeze) && data[:field_options]["date_only"].present?
  			hsh[:placeholder] = data[:placeholder]
  			hsh[:position] = data[:position] if data[:position]
  			arr << hsh
  		end
	    arr 
    end
  end


	#Try to move it inside itemform field class methods/ item class methods
	def col_type type
		field_type_key = Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[type].to_s
		field_type_key.slice!('custom_')    
		case field_type_key
		  when 'date_time'.freeze
		    'date'.freeze
		  when 'big_number'.freeze
		    'number'.freeze
		  else
		    field_type_key
		end
	end

	def db_field_type type,dependent = false
		case Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[type]
		  when :custom_dropdown
		    dependent ? :nested_field : :custom_dropdown
		  when :custom_big_number
		    :custom_number
		  when :custom_date_time
		    :custom_date
		  else
		    Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[type]
		end
	end

	def add_nested_levels field, parent_hsh,level = 2
		hsh = {}
		hsh[:label] = field["label"]
		hsh[:level] = level
		hsh[:id] = field["id"]
		hsh[:position] = field["position"]
		hsh[:type] = "dropdown".freeze
		hsh[:action] = field["action"] || "edit".freeze

		parent_hsh[:levels] << hsh
		add_nested_levels(field["fields"].first, parent_hsh, level+1) if field["fields"].first

	end

	def nested_choices data
		level_2 = data[:fields].first
		level_3 = level_2["fields"].first if level_2["fields"].any?
		data[:choices].collect { |c|
		  [c["value"], c["value"], sub_picklist_values(level_2,c["dependent_ids"]["choice"]).collect { |sub_c|
		        [sub_c["value"], sub_c["value"], sub_picklist_values(level_3,sub_c["dependent_ids"]["choice"]).collect { |i_c| [i_c["value"],i_c["value"]] } ] }
		  ]
		}
	end

	def sub_picklist_values field, dep_ids
		return [] unless  field
		(field["choices"].select {|choice| choice["id"].in?(dep_ids)})
	end


end