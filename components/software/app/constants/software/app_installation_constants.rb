module Software::AppInstallationConstants

	LOAD_OBJECT_EXCEPT = [:applications].freeze
	MIN_LENGTH_STRING = 3

	API_FIELD_MAPPING = { config_item_id: :installation_machine_id, application_version: :version, installed_date: :installation_date }.freeze
	DEFAULT_FIELDS = %w(config_item_id application_version installed_date installation_path).freeze

	JOIN_DEPENDENCIES = { asset: [:asset], user: [:asset, :user], department: [:asset, :department]}.freeze
	APPLICATIONS_SIDE_LOADING = ["app"].freeze
	JOIN_INFO = {
		asset: {
			table: "cmdb_config_items",
			join_type: "INNER",
			join_col: "cmdb_application_installations.config_item_id"
		}, 
		user: {
			table: "users",
			join_type: "LEFT",
			join_col: "cmdb_config_items.user_id"
		},
		department: {
			table: "itil_departments",
			join_type: "LEFT",
			join_col: "cmdb_config_items.department_id"
		}
	}.freeze

	PARENT_RESOURCE = %w(application_id).freeze
	BULK_ACTION_FIELD = %w(device_ids).freeze
	
	# Order By
	APP_INSTALLATIONS_ORDER_BY = ["version", "installed_date", "created_at"].freeze
	APPLICATIONS_ORDER_BY = ( APP_INSTALLATIONS_ORDER_BY | %w( status app )).freeze

	DEFAULT_ORDER_BY = :created_at
	ORDER_BY_MAPPING = {
		version: "application_version",
		status: "status_id",
		app: "name"
	}.freeze

	# Order Type
	DEFAULT_ORDER_TYPE = :desc
	ORDER_BY_JOIN_MAPPING = {
		status: :app
	}.freeze
	MAX_BULK_ITEMS = 100
end
