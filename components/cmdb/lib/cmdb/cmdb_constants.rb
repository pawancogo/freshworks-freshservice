# frozen_string_literal: true
module Cmdb::CmdbConstants

	CI_TYPES_ID_VS_LABEL = {}

	YAML.load_file("#{Rails.root}/config/ci_types.yml").each do |k, v|
	  CI_TYPES_ID_VS_LABEL.merge! (Cmdb::CmdbConstants.const_set(k.upcase, v)).invert
	end
	
	YAML.load_file("#{Rails.root}/config/ci_type_fields.yml").each do |k, v|
	  Cmdb::CmdbConstants.const_set(k, v)
	end

	YAML.load_file(Rails.root.join('config/asset_root_fields.yml')).each do |key, value|
		Cmdb::CmdbConstants.const_set(key, value.freeze)
	end
	
	DEFAULT_ASSET_TAG_PREFIX = "ASSET-"
	ASSET_TAG_PREFIX_MAX_LENGTH = 200
	ASSET_DISPLAY_DEFAULT_TYPE_FIELDS_PER_PAGE = 1000

  # search constants
  SEARCH_DOC_MAX_ARRAY_SIZE = 1000

	ALLOWED_UNIQUE_FIELDS = %w(name asset_tag).freeze

	DEFAULT_MANDATORY_FIELDS = %w(name ci_type).freeze

	DEFAULT_MANDATORY_PRODUCT_FIELDS = %w(name ci_type).freeze

	DEFAULT_MANDATORY_VENDOR_FIELDS = %w(name).freeze

	ALLOWED_API_FIELDS = %w(name required is_unique prefix auto_generate).freeze

  ACTIVITY_REPORTS_FIELDS_TYPE_BY_NAME = {
    aws_region_name: 'default_aws_region',
    health_name: 'default_health',
    product_name: 'default_product',
    vendor_name: 'default_vendor',
    domain_name: 'default_domain',
    asset_state_name: 'default_asset_state',
    aws_account_name: 'default_aws_account'
  }.freeze

	TABLE_NAME_TO_LEVEL = {
		"cmdb_ci_level_0_fields" => 0,
		"cmdb_ci_level_1_fields" => 1,
		"cmdb_ci_level_2_fields" => 2,
		"cmdb_ci_level_3_fields" => 3,
		"cmdb_ci_level_4_fields" => 4
	}

	ASSETS_COUNTER_INCREMENT = 'increment'
	ASSETS_COUNTER_DECREMENT = 'decrement'

	#When a default field is marked mandatory, the field is stored in DB. 
	#If any changes are made in this constant, migration is needed for the accounts which marked them mandatory/unique

PRODUCT_DEFAULT_FIELDS = {
      "name" => {
        label: "Name",
        field_type: "default_name",
        column_name: "name",
        col_type: "text",
        required: true,
        category: "general"
      },

      "ci_type" => {
        label: "ci Type",
        field_type: "default_ci_type",
        column_name: "zip",
        col_type: "dropdown",
        category: "assignment"
      },

      "manufacturer" => {
        label: "Manufacturer",
        field_type: "default_manufacturer",
        column_name: "primary_contact",
        col_type: "text",
        category: "general",
        field_options: {
          auto_generate: true
        }
      },
      "status" => {
        label: "status",
        field_type: "default_status",
        column_name: "impact",
        col_type: "dropdown",
        category: "general",
      },

       "mode_of_procurement" => {
        label: "Mode of procurement",
        field_type: "default_mode_of_procurement",
        column_name: "impact",
        col_type: "dropdown",
        category: "general",
      },

      "depreciation_type" => {
        label: "Depreciation Type",
        field_type: "default_depreciation_id",
        column_name: "zip",
        col_type: "dropdown",
        category: "assignment"
      }
  }.freeze

	CI_DEFAULT_FIELDS = {

			"name" => {
				label: "Display Name",
				field_type: "default_display_name",
				column_name: "name",
				col_type: "text",
				required: true,
				category: "general"
			},
			"asset_tag" => {
				label: "Asset Tag",
				field_type: "default_asset_tag",
				column_name: "asset_tag",
				col_type: "text",
				category: "general",
				field_options: {
					prefix: DEFAULT_ASSET_TAG_PREFIX,
					auto_generate: true
				}
			},
			"ci_type" => {
				label: "CI Type",
				field_type: "default_ci_type",
				column_name: "ci_type_id",
				col_type: "dropdown",
				required: true,
				category: "general"
			},
			"impact" => {
				label: "Impact",
				field_type: "default_impact",
				column_name: "impact",
				col_type: "dropdown",
				category: "general",
				field_choices: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS
			},
			"description" => {
				label: "Description",
				field_type: "default_description",
				column_name: "description",
				col_type: "paragraph",
				category: "general"
			},
			"location" => {
				label: "Location",
				field_type: "default_location",
				column_name: "location_id",
				col_type: "dropdown",
				category: "assignment"
			},
			"department" => {
				label: "Department",
				field_type: "default_department",
				column_name: "department_id",
				col_type: "dropdown",
				category: "assignment"
			},
			"managed_by" => {
				label: "Managed By",
				field_type: "default_managed_by",
				column_name: "agent_id",
				col_type: "dropdown",
				category: "assignment"
			},
			"used_by" => {
				label: "Used By",
				field_type: "default_used_by",
				column_name: "user_id",
				col_type: "dropdown",
				category: "assignment"
			},
			"assigned_on" => {
				label: "Assigned On",
				field_type: "default_assigned_on",
				column_name: "assigned_on",
				col_type: "date",
				category: "assignment"
			},
			"group" => {
				label: "Group",
				field_type: "default_group",
				column_name: "group_id",
				col_type: "dropdown",
				category: "assignment"
			},
			"end_of_life" => {
				label: "End of Life",
				field_type: "default_end_of_life",
				column_name: "end_of_life",
				col_type: "date_only",
				category: "general"
			}
	}.freeze

	DEVICE42_ID_FIELD = {
		'id': nil,
		'created_at': nil,
		'updated_at': nil,
		'asset_type_id': nil,
		'name': 'device42_id',
		'label': 'Device42 ID',
		'required': true,
		'is_unique': true,
		'field_type': 'text',
		'data_type': 'string',
		'default_field': true
	}

	USAGE_TYPE_FIELD = {
			label: "Usage Type",
			field_type: "default_usage_type",
			column_name: "usage_type",
			col_type: "dropdown",
			category: "general",
			field_choices: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS
	}.freeze

	COST_FIELDS = [
		{
			name: 'depreciation_type',
			label: 'Depreciation Type',
			col_type: 'dropdown'
		},
		{
			name: 'salvage',
			label: 'Salvage',
			col_type: 'number'
		}
	].freeze

	COLTYPE_VS_DATATYPE = {
		text: "string",
		bigint: "integer",
		integer: "integer",
		dropdown: "string",
		dropdown_blank: "string",
		date: "datetime",
		date_only: "datetime",
		checkbox: "boolean",
		number: "decimal",
		paragraph: "text",
		url: "string",
		phone_number: "string"
	}.freeze

	DEFAULT_ASSOCIATED_DROPDOWN_FIELD_NAME_MAPPING = {
		asset_type: "asset_type_id",
		location: "location_id",
		used_by: "user_id",
		managed_by: "agent_id",
		department: "department_id",
		group: "group_id",
		depreciation_type: "depreciation_id"
	}

	CI_DEFAULT_FIELDS_MAPPINGS_MOBILE = [
		["name", "cmdb.items.new.display_name", "text"],
		["asset_tag", "cmdb.items.new.asset_tag", "text"],
		["ci_type_id", "cmdb.items.new.type", "dropdown_blank"],
		["impact", "cmdb.items.new.impact", "dropdown_blank"],
		["description", "cmdb.items.new.description", "html_paragraph"],
		["location_id", "cmdb.import.location", "dropdown_blank"],
		["agent_id", "cmdb.items.new.managed_by", "dropdown_blank"],
		["department_id", "user.department", "dropdown_blank"],
		["group_id", "cmdb.items.new.group", "dropdown_blank"],
		["user_id", "cmdb.items.new.used_by", "requester"],
		["assigned_on", "cmdb.items.new.assigned_on", "date"],
		["end_of_life", "ci_type_fields.default_end_of_life", "date_only"],
		["workspace_id", "cmdb.items.new.workspace", "dropdown_blank"]
	].freeze

	CI_DEFAULT_FIELDS_MOBILE_TRANSLATION = CI_DEFAULT_FIELDS_MAPPINGS_MOBILE.each_with_object({}) { |value, hsh| hsh[value[0]] = value[1] }.freeze
	CI_DEFAULT_FIELDS_MOBILE_DOMTYPE = CI_DEFAULT_FIELDS_MAPPINGS_MOBILE.each_with_object({}) { |value, hsh| hsh[value[0]] = value[2] }.freeze
	MAX_LENGTH_STRING = 255
	# Bigint's limit is 8 and each is having 8 bits and 1 for sign bit. Refer ActiveRecord::Type::Integer.max_value.
	MAX_BIGINT_VAL = 1 << (8 * 8 - 1)
	MIN_BIGINT_VAL = -MAX_BIGINT_VAL
	MAX_DECIMAL_VAL = ((10**10) - 1) / (10**2) + 1
	MIN_DECIMAL_VAL = -MAX_DECIMAL_VAL
	MAX_COST_VAL = ((10**12) - 1) / (10**2) + 1  # contract cost format (12,2)
	MAX_INT_VAL = 1 << (4 * 8 - 1)
	MIN_INT_VAL = -MAX_INT_VAL
	ALLOWED_GROUP_BY_VALUES = %w(category)
	ALLOWED_TYPES_FOR_DETACH = %w(change incident cmdb_request).freeze
	CATALOG_REQUESTABLE_TYPE = "Catalog::RequestedItem".freeze
	# CD_REF_IDS = [110000000000000, 110010000000000, 110020000000000, 110010025000000, 110010030000000, 110020025000000, 110020030000000, 110010040000000, 110020040000000, 110030000000000, 110030005000000, 110040000000000, 110040005000000, 110050000000000, 110050005000000, 110090000000000, 110090005000000, 110100000000000, 110100005000000, 110060000000000, 110070000000000, 110060005000000, 110060010000000, 110070005000000, 110070010000000, 110120000000000, 110120005000000, 110120010000000, 110110000000000, 110110005000000, 110110010000000, 110130000000000, 110130005000000, 110130010000000, 110140000000000, 110140005000000, 110140010000000, 110150000000000, 110150005000000].freeze
	CLOUD_DISCOVERY_CI_TYPES = {
		cloud: 110000000000000,
		virtual_machine: 110010000000000,
		volume: 110020000000000,
		aws_vm: 110010025000000,
		azure_vm: 110010030000000,
		gcp_vm: 110010035000000,
		aws_disk: 110020025000000,
		gcp_disk: 110020035000000,
		azure_disk: 110020030000000,
		vmware_vcenter_vm: 110010040000000,
		vmware_vcenter_disk: 110020040000000,
		host: 110030000000000,
		vmware_vcenter_host: 110030005000000,
		cd_datacenter: 110040000000000,
		vmware_vcenter_datacenter: 110040005000000,
		datastore: 110050000000000,
		vmware_vcenter_datastore: 110050005000000,
		cd_network: 110090000000000,
		vmware_vcenter_network: 110090005000000,
		resourcepool: 110100000000000,
		vmware_vcenter_resourcepool: 110100005000000,
		image: 110060000000000,
		load_balancer: 110070000000000,
		aws_image: 110060005000000,
		azure_image: 110060010000000,
		gcp_image: 110060020000000,
		vmware_vcenter_image: 110060015000000,
		aws_lb: 110070005000000,
		azure_lb: 110070010000000,
		gcp_lb: 110070015000000,
		security_group: 110080000000000,
		aws_security_group: 110080005000000,
		azure_security_group: 110080010000000,
		gcp_security_group: 110080015000000,
		public_ip_address: 110120000000000,
		aws_public_ip_address: 110120005000000,
		azure_public_ip_address: 110120010000000,
		gcp_public_ip_address: 110120015000000,
		network_interface: 110110000000000,
		aws_network_interface: 110110005000000,
		azure_network_interface: 110110010000000,
		gcp_network_interface: 110110015000000,
		vpc: 110130000000000,
		aws_vpc: 110130005000000,
		azure_vpc: 110130010000000,
		gcp_vpc: 110130015000000,
		subnet: 110140000000000,
		aws_subnet: 110140005000000,
		azure_subnet: 110140010000000,
		gcp_subnet: 110140015000000,
		cd_database: 110150000000000,
		aws_rds: 110150005000000,
		gcp_bigquery_table: 110150010000000,
		key_pair:110160000000000,
		aws_key_pair:110160005000000,
		object_storage:110170000000000,
		aws_s3_bucket:110170005000000,
		key_vault:110180000000000,
		azure_key_vault:110180005000000,
		subscription:110190000000000,
		azure_subscription:110190005000000,
		resource_group:110200000000000,
		azure_resource_group:110200005000000,
		application_gateway:110210000000000,
		azure_application_gateway:110210005000000,
	  deployment: 110220000000000,
	  aws_deployment: 110220005000000,
	  namespace: 110230000000000,
	  aws_namespace: 110230005000000,
	  node: 110240000000000,
	  aws_node: 110240005000000,
	  pod: 110250000000000,
	  aws_pod: 110250005000000,
	  replica_set: 110260000000000,
	  aws_replica_set: 110260005000000,
		cd_service: 110270000000000,
	  aws_service: 110270005000000,
	  config_map: 110280000000000,
	  aws_config_map: 110280005000000,
	  job: 110290000000000,
	  aws_job: 110290005000000,
	  cron_job: 110300000000000,
	  aws_cron_job: 110300005000000,
	  daemon_set: 110310000000000,
	  aws_daemon_set: 110310005000000,
	  stateful_set: 110320000000000,
	  aws_stateful_set: 110320005000000,
		hardware: 115000000000000,
		computer: 115005000000000,
		server: 115005015000000,
		compute_host: 115005020000000,
		compute_vmware_vcenter_host: 115005020005000,
		compute_aws_vm: 115005015030000,
		compute_azure_vm: 115005015035000,
		compute_gcp_vm: 115005015040000,
		compute_vmware_vcenter_vm: 115005015045000,
		compute_node: 115005015050000,
		compute_aws_node: 115005015050005
	}.freeze

	DEPRECATED_CLOUD_ASSET_TYPES = [
		CLOUD_DISCOVERY_CI_TYPES[:host], CLOUD_DISCOVERY_CI_TYPES[:vmware_vcenter_host], CLOUD_DISCOVERY_CI_TYPES[:virtual_machine],
		CLOUD_DISCOVERY_CI_TYPES[:vmware_vcenter_vm], CLOUD_DISCOVERY_CI_TYPES[:aws_vm], CLOUD_DISCOVERY_CI_TYPES[:azure_vm],
		CLOUD_DISCOVERY_CI_TYPES[:gcp_vm], CLOUD_DISCOVERY_CI_TYPES[:node], CLOUD_DISCOVERY_CI_TYPES[:aws_node]
	].freeze

	TAKE_ACTION_SUPPORTED_CI_TYPES = [
		CLOUD_DISCOVERY_CI_TYPES[:aws_vm], CLOUD_DISCOVERY_CI_TYPES[:aws_disk], CLOUD_DISCOVERY_CI_TYPES[:aws_image], CLOUD_DISCOVERY_CI_TYPES[:aws_security_group], CLOUD_DISCOVERY_CI_TYPES[:aws_vpc], CLOUD_DISCOVERY_CI_TYPES[:aws_subnet], CLOUD_DISCOVERY_CI_TYPES[:aws_key_pair]
	].freeze
	CLOUD_DISCOVERY_REF_IDS = CLOUD_DISCOVERY_CI_TYPES.values.freeze
	# Currently its written as single constant when multiple
	# modules starts using the code, we can convert it to hash
	# and make it extensible for every module.
	CMDB_REQUEST_MAX_LIMIT = 100

	CMDB_REQUEST_IMPACT_ANALYZER_MAX_ANALYSIS_LEVEL = 5
  POSITION_INCREMENT_FOR_HARDWARE_CI_TYPE = 3
  DEFAULT_FIXTURE_HARDWARE_ASSET_TYPE_MAX_POSITION = 11
  DEFAULT_FIXTURE_COMPUTER_ASSET_TYPE_MAX_POSITION = 12
  CI_LEVEL0_COMPUTE_STRING_FIELD_COLUMNS = [:string_ci_51, :string_ci_52, :string_ci_53, :string_ci_54, :string_ci_55].freeze
  CI_LEVEL1_COMPUTE_STRING_FIELD_COLUMNS = [:string_ci_51, :string_ci_52, :string_ci_53, :string_ci_54, :string_ci_55, :string_ci_56].freeze

	# Check order_default_fields if any keys are renamed since order is based on keys present here
	def self.default_asset_fields
		default_fields = CI_DEFAULT_FIELDS.deep_dup
		default_fields.merge!("workspace" => {
			label: "Workspace",
			field_type: "default_workspace",
			column_name: "workspace_id",
			col_type: "dropdown",
			required: false,
			category: "general"
		}) if Account.current.multi_workspace_mode?
		default_fields
	end

	WAAS_CI_TYPES = [
		{ id: 'asset', label: 'Assets' },
		{ id: 'device', label: 'Devices' },
		{ id: 'resource', label: 'Resources' }
	].freeze
end
