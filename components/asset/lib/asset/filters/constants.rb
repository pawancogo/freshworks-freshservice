module Asset::Filters::Constants
  DEFAULT_ASSET_FILTERS = [
    { id:1, name: 'all_assets', conditions: []},
    { id: 2,
      name: 'assets_added_in_last_30_days',
      conditions: [
        {
          'condition' => 'created_at',
          'operator' => 'is_greater_than',
          'value' => Proc.new { "#{(Time.zone.now - 30.days).strftime("%d %b, %Y")} - #{Time.zone.now.strftime("%d %b, %Y")}" }
        },
      ]
    },
    { id:3,
      name: 'assets_with_warranty_expiring_in_next_30_days',
      conditions: [
        {
          'condition' => "#{Cmdb::CiLevel_0Field.table_name}.#{Cmdb::CiLevel_0Field.expiry_date_field.to_s}",
          'operator' => 'is_greater_than',
          'value' => Proc.new { "#{Time.zone.now.strftime("%d %b, %Y")} - #{(Time.zone.now + 30.days).strftime("%d %b, %Y")}" }
        },
        {
          'condition' => 'roots_ref_id',
          'operator' => 'is_in',
          'value' => "#{Cmdb::CmdbConstants::CI_TYPES[:hardware]}"
        },
      ]
    },
    { id: 4,
      name: 'assets_in_use',
      conditions: [
        {
          'condition' => "#{Cmdb::CiLevel_0Field.table_name}.#{Cmdb::CiLevel_0Field.asset_state_field.to_s}",
          'operator' => 'is_in',
          'value' => "#{Cmdb::CmdbHelper::IN_USE}"
        },
        {
          'condition' => 'roots_ref_id',
          'operator' => 'is_in',
          'value' => "#{Cmdb::CmdbConstants::CI_TYPES[:hardware]}"
        },
      ]
    },
    { id: 5, name: 'assets_by_type', conditions: []},
    {
      id: 6,
      name: 'trash',
      conditions: []
    }
  ].freeze

  DEFAULT_ASSET_FILTERS_NEW = DEFAULT_ASSET_FILTERS.deep_dup << ({
    id: 7,
    name: 'cloud_discovery',
    conditions: [
      { 'condition' => 'sources', 'operator' => 'is_in', 'value' => "AWS Discovery,Azure Discovery,GCP Discovery,VMware VCenter Discovery" },
      { 'condition' => 'roots_ref_id', 'operator' => 'is_in', 'value' => "#{Cmdb::CmdbConstants::CI_TYPES[:hardware]}" }
    ]
  }).freeze

  DEFAULT_ASSET_FILTERS_BY_ID = DEFAULT_ASSET_FILTERS.each_with_object({}) { |filter,res| res[filter[:id]] = filter }
  DEFAULT_ASSET_FILTERS_BY_NAME = DEFAULT_ASSET_FILTERS.each_with_object({}) { |filter,res| res[filter[:name]] = filter }
  DEFAULT_ASSET_FILTERS_BY_ID_NEW = DEFAULT_ASSET_FILTERS_NEW.index_by { |filter| filter[:id] }
  DEFAULT_ASSET_FILTERS_BY_NAME_NEW = DEFAULT_ASSET_FILTERS_NEW.index_by { |filter| filter[:name] }

  ALL_ASSETS_VIEW_COLUMNS = [
    {:name => 'name', :label => 'name', :position => 1, :selected => true},
    {:name => 'ci_type_name', :label => 'cmdb.labels.ci_type', :position => 2, :selected => true, :association => :ci_type, :join => "cmdb_ci_types", :column => "ci_type_name"}, # handle for asset to ci type
    {:name => 'location_name', :label => 'cmdb.labels.location', :position => 3, :selected => true, :association => :location, :join => "cmdb_locations", :column => "location_name"},
    {:name => 'used_by', :label => 'cmdb.items.new.used_by', :position => 4, :selected => true, :association => :user, :join => "users", :column => "used_by"},
    {:name => 'department_name', :label => 'cmdb.labels.department', :position => 5, :selected => true, :association => :department, :join => "itil_departments", :column => "department_name"},
    {:name => 'agent_name', :label => 'cmdb.items.new.managed_by', :position => 6, :selected => true, :association => :agent, :join => "agents", :column => "agent_name"},
    {:name => 'impact', :label => 'cmdb.items.new.impact', :selected => false, :position => 7, :constant_method => "business_impact"},

    {name: 'asset_tag', label: 'cmdb.items.new.asset_tag', selected: false, position: 8, column: "asset_tag"},
    {name: 'group_name', label: 'cmdb.items.new.group', selected: false, position: 9, association: :group, join: "groups", column: "group_name"},
    {name: 'end_of_life', label: 'ci_type_fields.default_end_of_life', selected: false, position: 10, column: "end_of_life"}
      # {:name => 'created_by', :label => I18n.t('cmdb.labels.author'), :position => 8, :selected => false, :constant => true},
      # {:name => 'created_at',:label => I18n.t('cmdb.labels.created_at'), :position => 9, :selected => false, :col_type => "date"},
      # {:name => 'updated_at',:label => I18n.t('cmdb.labels.updated_at'), :position => 10, :selected => false, :col_type => "date"}
    ].freeze

  ALL_ASSETS_VIEW_COLUMNS_ESM = ALL_ASSETS_VIEW_COLUMNS.dup.insert(6, {name: 'workspace', label: 'cmdb.items.new.workspace', selected: true, position: 8, association: :workspace, association_key: :display_id, join: "workspaces", column: "workspace_id"}).freeze

  ALL_ASSETS_VIEW_UI =  ALL_ASSETS_VIEW_COLUMNS.map{|f| f.select{|k,v| [:name,:position,:selected,:label].include? k}}.freeze
  ALL_ASSETS_VIEW_UI_ESM = ALL_ASSETS_VIEW_COLUMNS_ESM.map { |f| f.select { |k, _v| [:name, :position, :selected, :label].include? k } }.freeze

  ALL_ASSETS_VIEW_LABELS_BY_NAME = Hash[ ALL_ASSETS_VIEW_COLUMNS.map { |column| [ column[:name], column[:label] ] } ].merge('assigned_on' => 'ci_type_fields.default_assigned_on', 'ci_type_name' => "cmdb.labels.ci_type_assets", 'workspace_id' => 'cmdb.items.new.workspace').freeze

  REFERENCED_LEVEL_FIELDS = ["default_installed_machine","default_asset_state","default_product","default_vendor","default_domain","default_aws_account"]
  DISPLAY_ORDER_VS_FIELD_NAME =  {"0" => "created_at", "1" => "name", "2" => "ci_type_name" , "3" => "location_name", "4" => "used_by", "5" => "department_name"}

  ES_SORTABLE_COLUMNS = ["name", "ci_type_name", "location_name", "used_by", "department_name", "agent_name", "impact", "asset_tag", "group_name"].deep_freeze

  LINKABLE_MODELS = [:user, :department, :agent, :group].freeze

  DEFAULT_ASSOCIATIONS_LOAD = %i(ci_type group sources location user agent department) # to avoid N+1 load

  def self.current_user_department(params)
    return params[:department_id] unless params[:department_id].blank?
    department_ids = User.current.department_users.pluck(:department_id)
    return (department_ids.blank? ? "0" : department_ids.join(","))
  end

  def all_assets_view_columns
    Asset::FieldsWrapper.new.asset_data_table_fields.freeze
  end

  def all_assets_view_ui
    Asset::FieldsWrapper.new.asset_data_table_fields.freeze
  end
end
