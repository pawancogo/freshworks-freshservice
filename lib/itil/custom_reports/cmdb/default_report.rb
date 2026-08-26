module Itil::CustomReports::Cmdb::DefaultReport
	include Cmdb::CmdbConstants

	def self.cmdb_custom_report_data ci_types_hash, level_fields_name_hash, level_fields_id_hash
		[
		{ :name 		   => "Assets by Product",
		  :description 	   => "View the number of Assets listed by product",
		  :filter_hash 	   => [{:name=>"created_at", :fieldtype=>"default_report_date", :operator=>"time_period", :value=>"7"},
		  					   {:name=>"ci_type_id", :fieldtype=>"default_ci_type", :operator=>"is", :value=>"0"}],
		  :chart_metrics   => [{:chart_type=>2}, {:x_axis=>{:field_type=>1, :field_name=>"asset_id", :aggregate=>"count"}}, {:y_axis=>{:field_type=>2, :field_name=>"product_id"}}],
		  :attributes_list => {:group_by=>{:name=>"product_id",:label=>"Product",:field_type=>"default_product"},
		  					   :attr_list=>[{:name=>"display_id", :label=>"Asset ID", :field_type=>"general_display_id"},
		  					   {:name=>"name", :label=>"Asset Name", :field_type=>"general_name", :nested_fields=>[]}, 
							   {:name=>"user_id", :label=>"Used By", :field_type=>"general_used_by", :nested_fields=>[]}, 
							   {:name=>"ci_type_id", :label=>"Asset Type", :field_type=>"general_ci_type",:nested_fields=>[]},
							   {:name=>"department_id", :label=>"Department", :field_type=>"general_department", :nested_fields=>[]}, 
							   {:name=>"location_id", :label=>"Location", :field_type=>"general_location", :nested_fields=>[]},
							   {:name=>"product_id", :label=>"Product", :field_type=>"default_product", :nested_fields=>[]}]}
		},
		{ :name 		   => "Assets by Location",
		  :description 	   => "Maintain an inventory of all your assets by location",
		  :filter_hash 	   => [{:name=>"created_at", :fieldtype=>"default_report_date", :operator=>"time_period", :value=>"7"},
		  					   {:name=>"ci_type_id", :fieldtype=>"default_ci_type", :operator=>"is", :value=>"0"}],
		  :chart_metrics   => [{:chart_type=>1}, {:x_axis=>{:field_type=>2, :field_name=>"location_id"}}, {:y_axis=>{:field_type=>1, :field_name=>"asset_id", :aggregate=>"count"}}],
		  :attributes_list => {:group_by=>{:name=>"location_id",:label=>"Location",:field_type=>"general_location"},
		  					   :attr_list=>[{:name=>"display_id", :label=>"Asset ID", :field_type=>"general_display_id"},
		  					   {:name=>"name", :label=>"Asset Name", :field_type=>"general_name", :nested_fields=>[]}, 
							   {:name=>"user_id", :label=>"Used By", :field_type=>"general_used_by", :nested_fields=>[]}, 
							   {:name=>"ci_type_id", :label=>"Asset Type", :field_type=>"general_ci_type",:nested_fields=>[]},
							   {:name=>"department_id", :label=>"Department", :field_type=>"general_department", :nested_fields=>[]}, 
							   {:name=>"location_id", :label=>"Location", :field_type=>"general_location", :nested_fields=>[]},
							   {:name=>"product_id", :label=>"Product", :field_type=>"default_product", :nested_fields=>[]}]}
		},
		{ :name 		   => "Assets by Asset Type", 
		  :description 	   => "Maintain a report of all the assets by its Assets Type",
		  :filter_hash 	   => [{:name=>"created_at", :fieldtype=>"default_report_date", :operator=>"time_period", :value=>"7"},
		  					   {:name=>"ci_type_id", :fieldtype=>"default_ci_type", :operator=>"is", :value=>"0"}],
		  :chart_metrics   => [{:chart_type=>4}, {:x_axis=>{:field_type=>2, :field_name=>"ci_type_id"}}, {:y_axis=>{:field_type=>1, :field_name=>"asset_id", :aggregate=>"count"}}],
		  :attributes_list => {:group_by=>{:name=>"ci_type_id",:label=>"Asset Type",:field_type=>"default_ci_type"},
		  					   :attr_list=>[{:name=>"display_id", :label=>"Asset ID", :field_type=>"general_display_id"},
		  					   {:name=>"name", :label=>"Asset Name", :field_type=>"general_name", :nested_fields=>[]}, 
							   {:name=>"user_id", :label=>"Used By", :field_type=>"general_used_by", :nested_fields=>[]}, 
							   {:name=>"department_id", :label=>"Department", :field_type=>"general_department", :nested_fields=>[]}, 
							   {:name=>"location_id", :label=>"Location", :field_type=>"general_location", :nested_fields=>[]},
							   {:name=>"product_id", :label=>"Product", :field_type=>"default_product", :nested_fields=>[]}]}
		},
		{ :name 		   => "Hardware Assets by State", 
		  :description 	   => "Get a quick view of the current status of all hardware assets",
		  :filter_hash 	   => [{:name=>"created_at", :fieldtype=>"default_report_date", :operator=>"time_period", :value=>"7"},
		  					   {:name=>"ci_type_id", :fieldtype=>"default_ci_type", :operator=>"is", :value=>ci_types_hash[CI_TYPES[:hardware]]}],
		  :chart_metrics   => [{:chart_type=>4}, {:x_axis=>{:field_type=>2, :field_name=>level_fields_name_hash["default_asset_state"]}}, {:y_axis=>{:field_type=>1, :field_name=>"asset_id", :aggregate=>"count"}}],
		  :attributes_list => {:group_by=>{:name=>level_fields_name_hash["default_asset_state"],:label=>"Asset State",:field_type=>"default_asset_state",:ci_type_id=>level_fields_id_hash["default_asset_state"],:column_name=>"integer_ci_01",:level=>0},
		  					   :attr_list=>[{:name=>"display_id", :label=>"Asset ID", :field_type=>"general_display_id"},
		  					   {:name=>"name", :label=>"Asset Name", :field_type=>"general_name", :nested_fields=>[]}, 
							   {:name=>"user_id", :label=>"Used By", :field_type=>"general_used_by", :nested_fields=>[]}, 
							   {:name=>"department_id", :label=>"Department", :field_type=>"general_department", :nested_fields=>[]}, 
							   {:name=>"location_id", :label=>"Location", :field_type=>"general_location", :nested_fields=>[]},
							   {:name=>"product_id", :label=>"Product", :field_type=>"default_product", :nested_fields=>[]}]}
						
		},
		{ :name 		   => "Assets associated to Incidents",
		  :description 	   => "View the list of Assets by the number of incidents associated with them.",
		  :filter_hash 	   => [{:name=>"created_at", :fieldtype=>"default_report_date", :operator=>"time_period", :value=>"7"}, 
		  					   {:name=>"ci_type_id", :fieldtype=>"default_ci_type", :operator=>"is", :value=>"0"}, 
		  					   {:name=>"associated_incidents_count", :fieldtype=>"rs_incidents_count", :operator=>"greater_than_or_eql", :value=>"1"}],
		  :chart_metrics   => [{:chart_type=>1}, {:x_axis=>{:field_type=>2, :field_name=>"impact"}}, {:y_axis=>{:field_type=>1, :field_name=>"associated_incidents_count", :aggregate=>"sum"}}],
		  :attributes_list => {:group_by=>{:name=>"impact", :label=>"Impact", :field_type=>"general_impact"}, 
		  					   :attr_list=>[{:name=>"name", :label=>"Asset Name", :field_type=>"general_name"}, 
		  					   	{:name=>"display_id", :label=>"Asset ID", :field_type=>"general_display_id"},
		  					   	{:name=>"impact", :label=>"Impact", :field_type=>"general_impact"},
		  					   	{:name=>"user_id", :label=>"Used By", :field_type=>"general_used_by"},
		  					   	{:name=>"location_id", :label=>"Location", :field_type=>"general_location"},
		  					   	{:name=>"associated_incidents_count", :label=>"Associated Incidents", :field_type=>"rs_incidents_count"},
		  					   	{:name=>"department_id", :label=>"Department", :field_type=>"general_department"}]}
						
		}

		]
	end

end


