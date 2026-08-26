# frozen_string_literal: true
module Cloud
  module CloudConstants
    SORTABLE_BASE_FIELDS = %w(id created_at updated_at name impact asset_tag end_of_life display_id).freeze

    CLOUD_ASSOCIATIONS = [:location, :user, :department, :agent, :group]

    ASSOCIATION_INFO = {
      ci_type_name: {
        table_name: 'cmdb_ci_types',
        base_col: 'ci_type_id',
        join_col: 'id',
        column_name: 'label'
      },
      group_name: {
        table_name: 'groups',
        base_col: 'group_id',
        join_col: 'id',
        column_name: 'name'
      },
      agent_name: {
        table_name: 'users',
        base_col: 'agent_id',
        join_col: 'id',
        column_name: 'name'
      },
      location_name: {
        table_name: 'cmdb_locations',
        base_col: 'location_id',
        join_col: 'id',
        column_name: 'name'
      },
      used_by: {
        table_name: 'users',
        base_col: 'user_id',
        join_col: 'id',
        column_name: 'name'
      },
      department_name: {
        table_name: 'itil_departments',
        base_col: 'department_id',
        join_col: 'id',
        column_name: 'name'
      }
    }.deep_freeze

    EXPORT_FIELDS_MAP = {
      name: 'name',
      asset_tag: 'asset_tag',
      ci_type_id: 'ci_type_name',
      impact: 'business_impact',
      description: 'description',
      end_of_life: 'end_of_life',
      location_id: 'location_name',
      department_id: 'department_name',
      agent_id: 'managed_by_email',
      user_id: 'used_by_email',
      assigned_on: 'assigned_on',
      group_id: 'group_name',
      workspace_id: 'workspace_id'
    }.deep_freeze

    EXPORT_FORMATS = %w(csv xlsx).freeze
    EXPORT_MODES = %w(current_view asset_type).freeze
    CLOUD_EXPORT_PERMISSIBLE_FIELDS = %w(ci_type_id format filters fields include_subtypes filter_view_metadata export_mode).freeze
    DEFAULT_SORTABLE_FIELDS = ( SORTABLE_BASE_FIELDS | ASSOCIATION_INFO.keys.map { |key| key.to_s } ).freeze
    DEFAULT_FILTERABLE_FIELDS = %w(ci_type_id user_id department_id location_id group_id agent_id created_at updated_at impact author_type end_of_life is_discovery_enabled).freeze
    STATIC_VIEWS_TO_DEFAULT_FILTER_NAME = {
       'all_assets' => 'all_assets',
       'assets_added_in_last_30_days' => 'assets_added_in_last_30_days',
       'deleted' => 'trash'
    }.freeze
    EXPORT_VIEW_ID_MAPPER = {
      'all' => 'all_cloud_assets',
      'last_30_days' => 'cloud_assets_added_in_last_30_days'
    }.freeze
    PERMITTED_FILTER_PARAMS = %w(include search filter_name query_hash).freeze
    CLOUD_CATALOG_ITEMS_MAP = {
      110010025000000 => {
        'Start Instance': 'Start Instance - AWS',
        'Stop Instance': 'Stop Instance - AWS',
        'Resize Instance': 'Resize Instance - AWS',
        'Terminate Instance': 'Terminate Instance - AWS',
        'Reboot Instance': 'Reboot Instance - AWS'
      },
      110020025000000 => {
        'Delete Disk': 'Delete Disk - AWS',
        'Attach Disk': 'Attach Disk - AWS',
        'Detach Disk': 'Detach Disk - AWS'
      },
      110130005000000 => {
        'Delete VPC': 'Delete VPC - AWS'
      },
      110140005000000 => {
        'Delete Subnet': 'Delete Subnet - AWS'
      },
      110080005000000 => {
        'Delete Security Group': 'Delete Security Group - AWS'
      },
      110160005000000 => {
        'Delete Key Pair': 'Delete Key Pair - AWS'
      },
      110060005000000 => {
        'Delete Image': 'Delete Image - AWS'
      }
    }.deep_freeze
    CLOUD_CATALOG_CATEGORY_NAME = 'Cloud'.freeze
  end
end
