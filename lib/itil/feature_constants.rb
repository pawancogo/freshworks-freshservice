module Itil::FeatureConstants

	# Add folder name of components having fixtures
	FIXTURE_PATHS = (['db/itil/fixtures'] + %w[change itil pom solution asset contract cmdb ticket sla problem].each_with_object([]) { |component, paths| paths.push("components/#{component}/db/fixtures") }).freeze
	FS_FIXTURES = FIXTURE_PATHS.each_with_object([]) { |dir, array| array.push(*Dir.entries("#{Rails.root}/#{dir}").select {|f| f =~ /.rb$/ }) }
	
	# Used for ESM signup
	ALL_FIXTURES_PATHS = Itil::FeatureConstants::FIXTURE_PATHS + %w(db/fixtures)
	ALL_FIXTURES = ALL_FIXTURES_PATHS.each_with_object([]) { |dir, array| array.push(*Dir.entries("#{Rails.root}/#{dir}").select { |f| f =~ /.rb$/ }) }

	# since we are using default folders or solutions in show page of itil modules, so running solution fixtures for that purpose.
	EMP_ONBOARDING_FIXTURES = ["965_employee_onboarding_forms.rb", "970_employee_onboarding_template.rb", "980_onboarding_kits.rb"]
	EMP_OFFBOARDING_FIXTURES = ['1140w_offboarding_templates.rb', '1130w_offboarding_email_notifications.rb', '1100w_employee_offboarding_forms.rb',  '1110w_offboarding_asset_forms.rb', '1120w_offboarding_software_forms.rb']

	SANDBOX_FIXTURES = %w[010_priority_matrix.rb 040_email_notifications.rb 042_canned_response_folders.rb 060_wf_filters.rb 070_scoreboard.rb 809_vendor_form.rb 830_itil_email_notifications.rb 914_cmdb_contract_types.rb 916_sam_form.rb 920_itil_wf_filters.rb 940_ad_user_field_mappings.rb 021_solutions.rb 990_fr_project_email_notifications.rb 812_purchase_order_forms.rb 813_purchase_order_email_notification.rb 991_time_sheet_form.rb 825_cmdb_relationships.rb 919_discovery_registration_secrets.rb 873_config_item_sources.rb] + EMP_ONBOARDING_FIXTURES + EMP_OFFBOARDING_FIXTURES

	CMDB_FIXTURE = [809, 810, 825, 850, 855, 865, 870, 873, 874, 895, 916, 917, 919, 940]
	CONTRACT_FIXTURE = [ 914 ]
	REPORT_FIXTURE = [930, 935]
	ASSETS_FIXTURE = (CMDB_FIXTURE + CONTRACT_FIXTURE + REPORT_FIXTURE )
	SAMPLE_FIXTURE = [ 845, 875, 915, 950]
	CHANGE_MANAGEMENT_FIXTURE = [ 960 ]

	#TABLES

	CMDB_TABLES = [ "itil_vendors",
					"itil_products",
					"itil_product_vendors",
					"cmdb_ci_relationships",
					"cmdb_relationship_types",
					"cmdb_ci_types",
					"cmdb_ci_type_fields",
					"cmdb_nested_fields",
					"cmdb_ci_type_field_values",
					"cmdb_picklist_values",
					"cmdb_blacklisted_software",
					"cmdb_software",
					"cmdb_requests",
					"cmdb_components",
					"cmdb_expenses",
					"cmdb_finance_depreciations",
					"cmdb_config_items",
					"cmdb_ci_level_0_fields",
					"cmdb_ci_level_1_fields",
					"cmdb_ci_level_2_fields",
					"cmdb_ci_level_3_fields",
					"cmdb_ci_level_4_fields",
					"itil_probes",
					"itil_scan_agents",
					"ad_user_field_mappings",
					"cmdb_applications",
					"cmdb_application_categories",
					"cmdb_application_installations",
					"cmdb_application_users",
					"cmdb_source_mappings",
					"itil_field_choices",
					"cmdb_application_installations",
					"itil_vendor_field_data",
					"itil_vendor_text_field_data",
					"cmdb_application_user_additional_data",
					"cmdb_application_text_field_data",
					"cmdb_application_field_data",
          'cmdb_application_insights',
          "asset_candidates",
          'asset_assignment_histories',
          'itil_scan_agent_data_trends',
          'itil_probe_data_trends'
				  ]
	ADDITIONAL_CMDB_TABLE_CONDITIONS = {
		"itil_field_choices" => "field_type in (#{Itil::FieldChoice::FIELD_TYPE[:cmdb_application_source]}, #{Itil::FieldChoice::FIELD_TYPE[:cmdb_config_item_source]}, #{Itil::FieldChoice::FIELD_TYPE[:cmdb_application_user_source]})"
	}
	CONTRACT_TABLES = ["cmdb_contract_types"] # Remaining contract tables are cleared in billing.rb
	REPORT_TABLES   = [
			            "scheduled_tasks",        # order of table names to be maintained
					    "schedule_configurations",
					    "itil_custom_reports"
					  ]
	FEATURE_TABLES 	= (CMDB_TABLES + CONTRACT_TABLES)
end 