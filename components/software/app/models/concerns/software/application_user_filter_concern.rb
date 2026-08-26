# frozen_string_literal: true
module Software::ApplicationUserFilterConcern
  extend ActiveSupport::Concern

  USAGE_DATA_BIT_COUNT = "BIT_COUNT(usage_data & #{Software::ApplicationConstants::USAGE_MASK_CONSTANT})"
  USAGE_PERCENTAGE = "(#{USAGE_DATA_BIT_COUNT} / (case when (DATEDIFF(CURDATE(), first_used) + 1 > 60) then 60 else DATEDIFF(CURDATE(), first_used) + 1 end) * 100)".freeze

  DEFAULT_FILTER_COLUMNS = {
    'users.delta':   {container: :boolean},
    'users.deleted': {container: :boolean},
    contract_id: { container: :nil },
    department_id:  { container: :numeric_delimited },
    usage_percentage:  { container: :numeric },
    source: { container: :numeric_delimited },
    assigned_date:  { container: :time },
    first_seen:  { container: :time },
    last_seen:  { container: :time }
  }.deep_freeze

  FILTER_VALUE_LITERALS_MAPPING = {
    assigned_date: Software::ApplicationConstants::DATE_LITERAL_MAPPING,
    first_seen: Software::ApplicationConstants::DATE_LITERAL_MAPPING,
    last_seen: Software::ApplicationConstants::DATE_LITERAL_MAPPING
  }.deep_freeze

  FILTER_KEY_LITERALS_MAPPING = {
    department_id: 'itil_department_users.department_id',
    first_seen: 'cmdb_application_users.first_used',
    last_seen:  'cmdb_application_users.last_used',
    assigned_date: 'cmdb_application_users.allocated_date',
    license_type: 'cmdb_application_user_additional_data.data',
    source: 'cmdb_source_mappings.source_id',
    usage_percentage: "ROUND(#{USAGE_PERCENTAGE})"
  }.deep_freeze

  JSON_FILTER_CONDITIONS = %w(license_type)

  USER_FILTER_ADDITIONAL_CONDITIONS = {
    active: "#{USAGE_PERCENTAGE} >= ? AND cmdb_application_users.first_used IS NOT NULL AND cmdb_application_users.last_used IS NOT NULL",
    low_usage: "#{USAGE_PERCENTAGE} < ? AND #{USAGE_PERCENTAGE} > 0 AND cmdb_application_users.first_used IS NOT NULL AND cmdb_application_users.last_used IS NOT NULL",
    no_usage: "#{USAGE_DATA_BIT_COUNT} = 0 AND cmdb_application_users.first_used IS NOT NULL AND cmdb_application_users.last_used IS NOT NULL",
    no_usage_data: 'cmdb_application_users.first_used IS NULL OR cmdb_application_users.last_used IS NULL'
  }.freeze

  DEFAULT_APPLICATION_USER_FILTERS = {
    deactivated: [
      {
        condition: 'users.delta',
        operator: :is,
        value: true
      },
      {
        condition: 'users.deleted',
        operator: :is,
        value: true
      }
    ],
    unlicensed: [
      {
        condition: 'contract_id',
        operator: :is_not_provided,
      }
    ]
  }.deep_freeze

  FILTER_JOIN_TABLES = {
    department_id: [:users, :department_users],
    'cmdb_application_user_additional_data.data': [:additional_data],
    source_id: [:cmdb_source_mappings]
  }.deep_freeze

  JOIN_INFO = {
    users: {
      table_name: 'users',
      base_table: 'cmdb_application_users',
      join_col: 'id',
      base_col: 'user_id',
      join_type: 'LEFT'
    },
    license: {
      table_name: 'cmdb_contracts',
      base_table: 'cmdb_application_users',
      join_col: 'contract_id',
      join_type: 'LEFT'
    },
    department_users: {
      table_name: 'itil_department_users',
      base_table: 'users',
      join_col: 'user_id',
      base_col: 'id',
      join_type: 'INNER'
    },
    additional_data: {
      table_name: 'cmdb_application_user_additional_data',
      base_table: 'cmdb_application_users',
      join_col: 'application_user_id',
      base_col: 'id',
      join_type: 'INNER'
    },
    cmdb_source_mappings: {
      table_name: 'cmdb_source_mappings',
      base_table: 'cmdb_application_users',
      join_col: 'item_id',
      base_col: 'id',
      additional_condition: "cmdb_source_mappings.item_type = #{Cmdb::SourceMapping::ITEM_TYPES[:application_user]}",
      join_type: 'INNER'

    },
  }.deep_freeze
end
