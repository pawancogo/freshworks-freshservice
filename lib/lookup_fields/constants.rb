# frozen_string_literal: true
module LookupFields
  module Constants
  extend ActiveSupport::Concern

  # [id, datasource, filters_supported, datasource_class, account_association]
  DATA_SOURCES = [
    [1, :locations, [], 'Cmdb::Location', :cmdb_locations, :cmdb_locations],
    [2, :requesters, %i(department_id location_id requester_group_id portal_ids), 'User', :requesters, :associated_users],
    [3, :agents, %i(department_id location_id agent_group_id portal_ids), 'User', :users, :global_agents],
    [4, :assets, %i(department_id location_id ci_type_id), 'Cmdb::ConfigItem', :config_items, :config_items],
    [5, :all_users, %i(department_id location_id portal_ids), 'User', :users, :associated_users],
    [6, :departments, [], 'Itil::Department', :departments, :departments],
    [7, :vendors, [], 'Itil::Vendor', :itil_vendors, :itil_vendors],
    [8, :agent_groups, [], 'Group', :groups, :groups],
    [9, :requester_groups, [], 'Itil::RequesterGroup', :requester_groups, :requester_groups]
  ].freeze

  ITAM_DATA_SOURCES = [
    [10, :itam_assets, %i(department_id location_id type_id), 'LookupFields::ItamEntitiesHandler', '/api/_/itam/asset/autocomplete/'],
    [11, :itam_business_services, %i(department_id application_type_id), 'LookupFields::ItamEntitiesHandler', '/api/_/itam/businessservice/autocomplete/'],
    [12, :itam_devices, %i(department_id location_id type_id physicalsubtype_id virtualsubtype_id), 'LookupFields::ItamEntitiesHandler', '/api/_/itam/device/autocomplete'],
    [13, :itam_resources, %i(department_id), 'LookupFields::ItamEntitiesHandler', '/api/_/itam/resource/autocomplete/']
  ].freeze
  # Feature-based data source exclusion # Feature → Datasources mapping
  FEATURE_BASED_DATA_SOURCES = {
    cmdb: [:vendors]
  }.freeze

  # Eg: {10 => /api/_/itam/asset/autocomplete/}
  ITAM_LINK_BY_DATA_SOURCE_ID = Hash[ITAM_DATA_SOURCES.map { |entry| [entry[0].to_s, entry.last.to_s] }].freeze

  # Eg: {10 => :assets, 11 => :business_services, 12 => :devices, 13 => :resources}
  ITAM_LOOKUP_DATA_SOURCE_ID_TO_CI_CATEGORY = Hash[ITAM_DATA_SOURCES.map { |entry| [entry[0], entry[1].to_s.sub('itam_', '').to_sym] }].freeze
  # Eg: {'itam_assets' => :assets, 'itam_business_services' => :business_services, 'itam_devices' => :devices, 'itam_resources' => :resources}
  ITAM_LOOKUP_DATA_SOURCE_TO_CI_CATEGORY = Hash[ITAM_DATA_SOURCES.map { |entry| [entry[1].to_s, entry[1].to_s.sub('itam_', '').to_sym] }].freeze
  # Starter plan does not have assets module, this is used to populate data sources in ticket lookup fields.
  DATA_SOURCES_WITHOUT_ASSETS = [
    [1, :locations, [], 'Cmdb::Location', :cmdb_locations],
    [2, :requesters, %i(department_id location_id portal_ids requester_group_id), 'User', :requesters],
    [3, :agents, %i(department_id location_id portal_ids agent_group_id), 'User', :users],
    [5, :all_users, %i(department_id portal_ids location_id), 'User', :users],
    [6, :departments, [], 'Itil::Department', :departments],
    [7, :vendors, [], 'Itil::Vendor', :itil_vendors]
  ].freeze

  # Lookup Field's Data Sources for Asset Type Fields
  # # Datasource IDs 10–13 are reserved for ITAM data sources. Do not use them here.
  DATA_SOURCES_FOR_ASSETS = [
    [1, :locations, [], 'Cmdb::Location', :cmdb_locations],
    [2, :requesters, %i(department_id location_id portal_ids requester_group_id), 'User', :requesters],
    [3, :agents, %i(department_id location_id portal_ids agent_group_id), 'User', :users],
    [4, :assets, %i(department_id location_id ci_type_id), 'Cmdb::ConfigItem', :config_items],
    [5, :all_users, %i(department_id portal_ids location_id), 'User', :users],
    [6, :departments, [], 'Itil::Department', :departments],
    [8, :agent_groups, [], 'Group', :groups],
    [9, :requester_groups, [], 'Itil::RequesterGroup', :requester_groups]
  ].freeze

  FILTER_TABLES = {
    location_id: :cmdb_locations,
    department_id: :departments,
    portal_ids: :portals,
    ci_type_id: :ci_types,
    agent_group_id: :groups,
    requester_group_id: :requester_groups
  }.freeze

  HIDDEN_FILTERS = {
    assets: %i(ci_type_ref_id)
  }.freeze

  # Eg: {4 => :assets}
  DATA_SOURCES_TOKEN_BY_KEY = Hash[DATA_SOURCES.map { |i| [i[0], i[1]] }].freeze
  # Eg: {10 => :itam_assets, 11 => :itam_business_services, 12 => :itam_devices, 13 => :itam_resources}
  ITAM_DATA_SOURCES_TOKEN_BY_KEY = Hash[ITAM_DATA_SOURCES.map { |i| [i[0], i[1]] }].freeze
  # Eg: {assets: 4}
  DATA_SOURCES_BY_TOKEN = DATA_SOURCES_TOKEN_BY_KEY.invert.freeze
  # Eg: {itam_assets: 10, itam_business_services: 11, itam_devices: 12, itam_resources: 13}
  ITAM_DATA_SOURCES_BY_TOKEN = ITAM_DATA_SOURCES_TOKEN_BY_KEY.invert.freeze
  # Eg: {4 => 'Cmdb::ConfigItem'}
  DATA_SOURCE_CLASSES = Hash[DATA_SOURCES.map { |i| [i[0], i[3]] }].freeze
  # Eg: {10 => 'LookupFields::ItamEntitiesHandler', 11 => 'LookupFields::ItamEntitiesHandler', 12 => 'LookupFields::ItamEntitiesHandler', 13 => 'LookupFields::ItamEntitiesHandler'}
  ITAM_DATA_SOURCE_CLASSES = Hash[ITAM_DATA_SOURCES.map { |i| [i[0], i[3]] }].freeze

  ITAM_DATA_SOURCE_CLASSES_ANALYTICS = Hash[ITAM_DATA_SOURCES.map { |i| [i[0], "Itam::#{i[1].to_s.sub('itam_', '').singularize.camelize}"] }].freeze
  # Eg: {assets: [:department_id, :location_id, :ci_type_id]}
  DATA_SOURCE_FILTERS = Hash[DATA_SOURCES.map { |i| [i[1], i[2]] }].freeze
  # Eg: {itam_devices: [:department_id, :location_id], itam_resources: [:department_id, :location_id], itam_assets: [:department_id, :location_id], itam_business_services: [:department_id, :location_id]}
  ITAM_DATA_SOURCE_FILTERS = Hash[ITAM_DATA_SOURCES.map { |i| [i[1], i[2]] }].freeze

  # Lookup field resources that are local to workspace for MSP
  MSP_LOCAL_DATA_SOURCES = %w(locations departments requesters all_users).freeze

  LOOKUP_USER_DATA_SOURCES = %w(requesters all_users).freeze

  # Eg: {assets: :config_items}
  ACCOUNT_ASSOCIATIONS = Hash[DATA_SOURCES.map { |i| [i[1], i[4]] }].freeze

  # Eg: {4 => :config_items}
  ACCOUNT_ASSOCIATIONS_BY_KEY = Hash[DATA_SOURCES.map { |i| [i[0], i[4]] }].freeze

  I18N_PREFIX_DS = 'lookup_fields.data_src.'
  I18N_PREFIX_COND = 'lookup_fields.filter.'

  LOOKUP_LINK = '/lookup_choices'
  # API V2 doesn't support autocomplete search for all models at the moment.
  # So adding separate endpoint to search entities for lookup field configuration
  LOOKUP_CONDITION_LINK = '/lookup/admin?datasource='

  LOOKUP_DATA_TYPES = {
    bigint: 1
    # boolean: 2,
    # string: 3
  }.freeze

  ASSETS = 'assets'
  LOCATIONS = 'locations'
  REQUESTERS = 'requesters'
  AGENTS = 'agents'
  ALL_USERS = 'all_users'
  DEPARTMENTS = 'departments'
  VENDORS = 'vendors'

  # LOOKUP_DATA_TYPES_BY_TOKEN = LOOKUP_DATA_TYPES.invert

  LOOKUP_FIELD_SUPPORTED_MODULES = {
    service_catalog: 1,
    employee_onboarding: 2
    # ticket: 2
  }.freeze

  MAX_LOOKUP_FIELD_COUNT = 10

  PAGE_LIMIT = 30

  USER_LOOKUP_DATASOURCES = [DATA_SOURCES_BY_TOKEN[:requesters], DATA_SOURCES_BY_TOKEN[:agents], DATA_SOURCES_BY_TOKEN[:all_users]]

  ASSET_TYPE_FIELD_SUPPORTED_DATA_SOURCES = [DATA_SOURCES_BY_TOKEN[:agent_groups], DATA_SOURCES_BY_TOKEN[:requester_groups]]

  DATA_SOURCES_BY_CLS = DATA_SOURCES.each_with_object({}) do |i, hsh|
    hsh[i[3]] ||= []
    hsh[i[3]] << i[0]
  end

  # Eg: [1, 2, 3, 4, 5, 6]
  DATA_SOURCES_KEYS = DATA_SOURCES.map { |i| i[0] }.freeze

  # conditions are stored as serialized JSON string in formserv.
  def parse_conditions(conditions)
    begin
      return conditions if !conditions.is_a?(String)
      JSON.parse(conditions) if conditions.present?
    rescue JSON::ParserError
      # TODO: What to do in case of parse error?. We would expose all results by setting [] for conditions
      []
    end
  end

  # Once the custom lookup is GA for each module, the flag will be cleaned up by setting the value as "true" instead of ERM flag
  CUSTOM_LOOKUP_SUPPORTED_MODULES_MAPPING = {
    'ticket' => -> { Account.current.ticket_custom_lookup? },
    'change' => -> { true },
    'asset' => -> { Account.current.itam_asset_custom_lookup? }
  }.freeze

  def fetch_datasources(key, module_name = nil)
    WorkspaceStrategies::Helpers::TicketField.fetch(key, module_name).freeze
  end
  end
end
