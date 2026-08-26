# frozen_string_literal: true
module Itil::BusinessObject::BoConstants
  include Lego::Constants

  DROP_DOWN_SOURCE = [
      { name: :ticket, label: 'Ticket', id: 0, field_mod: 'Helpdesk::TicketField', choice_mod: 'Helpdesk::PicklistValue' },
      { name: :problem, label: 'Problem', id: 1, field_mod: 'Itil::CustomFormField', choice_mod: 'Itil::PicklistValue' },
      { name: :change, label: 'Change', id: 2, field_mod: 'Itil::CustomFormField', choice_mod: 'Itil::PicklistValue' },
      { name: :release, label: 'Release', id: 3, field_mod: 'Itil::CustomFormField', choice_mod: 'Itil::PicklistValue' },
      { name: :requester, label: 'Requester', id: 4, field_mod: 'ContactField', choice_mod: 'ContactFieldChoice' },
      { name: :service_item, label: 'Service items', id: 5, field_mod: '', choice_mod: '' },
      { name: :service_catalog_shared_fields, label: 'Service catalog shared fields', id: 6, field_mod: 'ServiceCatalog::ReferenceFormField', choice_mod: 'ServiceCatalog::ReferenceFormFieldChoice' }
  ]

  LOOKUP_SOURCE = [ # NOTE: Do not use 1000, 1001 for id, it is already taken for ITAM custom lookup source defined in next constant.
      { name: :asset, label: 'Assets', id: 0, reader_name: 'asset', mod: 'Cmdb::ConfigItem', lego_id: 1, association: 'Cmdb::ConfigItem', configuration_type: :AssetConfiguration },
      { name: :requester, label: 'Requesters', id: 1, reader_name: 'requester_id', mod: 'User', lego_id: 2, association: 'User', configuration_type: :UserConfiguration },
      { name: :agent, label: 'Agents', id: 2, reader_name: 'owner_id', mod: 'User', lego_id: 3, association: 'User', configuration_type: :AgentConfiguration },
      { name: :department, label: 'Departments', id: 3, reader_name: 'department_id', mod: 'Itil::Department', lego_id: 4, association: 'Itil::Department', configuration_type: :DepartmentConfiguration },
      { name: :service_item, label: 'Service items', id: 4, reader_name: 'requested_catalog_items', mod: 'Catalog::Item', lego_id: 5, association: 'Catalog::Item', configuration_type: :CatalogItemConfiguration },
      { name: :group, label: 'Groups', id: 5, reader_name: 'group_id', mod: 'Group', lego_id: 6, association: 'Group', configuration_type: :AgentGroupConfiguration },
      { name: :location, label: 'Locations', id: 6, reader_name: 'locations', mod: 'Cmdb::Location', lego_id: 7, association: 'Cmdb::Location', configuration_type: :LocationConfiguration },
      { name: :cab, label: 'Cab', id: 7, reader_name: 'cabs', mod: 'Group', lego_id: 8, association: 'Cab', configuration_type: :CabConfiguration },
      { name: :custom_object, label: 'Custom Objects', id: -1, reader_name: 'custom_object', mod: 'Lego::LegoRecord', association: 'Itil::BusinessObject', configuration_type: :BusinessObjectConfiguration }
  ]

  CUSTOM_LOOKUP_SOURCE_FOR_ITAM = {
    asset_type: 1000,
    physical_subtype: 1001
  }

  ITAM_LOOKUP_READER_NAME = {
    asset_type: 'asset_types',
    physical_subtype: 'physical_subtypes'
  }

  DD_SOURCE_ID_BY_NAME = {}.tap { |h| DROP_DOWN_SOURCE.each { |f| h[f[:name]] = f[:id] } }
  DD_SOURCE_NAME_BY_ID = DD_SOURCE_ID_BY_NAME.invert
  DD_FIELD_MOD_BY_ID = {}.tap { |h| DROP_DOWN_SOURCE.each { |f| h[f[:id]] = f[:field_mod] } }
  DD_CHOICE_MOD_BY_ID = {}.tap { |h| DROP_DOWN_SOURCE.each { |f| h[f[:id]] = f[:choice_mod] } }
  DROP_DOWN_SOURCE_FOR_BUSINESS_WS = DROP_DOWN_SOURCE.reject { |source| CommonConstants::ITIL_MODULES.include?(source[:name]) }

  LOOKUP_ID_BY_NAME = {}.tap { |h| LOOKUP_SOURCE.each { |f| h[f[:name]] = f[:id] } }
  LOOKUP_NAME_BY_ID = LOOKUP_ID_BY_NAME.invert
  LOOKUP_MOD_BY_ID = {}.tap { |h| LOOKUP_SOURCE.each { |f| h[f[:id]] = f[:mod] } }
  LOOKUP_MOD_BY_READER_NAME = {}.tap { |h| LOOKUP_SOURCE.each { |f| h[f[:reader_name]] = f[:mod] } }
  LOOKUP_READER_NAME_BY_ID = {}.tap { |h| LOOKUP_SOURCE.each { |f| h[f[:id]] = f[:reader_name] } }
  LOOKUP_LEGO_ID_BY_ID = {}.tap { |h| LOOKUP_SOURCE.each { |f| h[f[:id]] = f[:lego_id] } }
  LOOKUP_READER_NAME_BY_NAME = LOOKUP_SOURCE.each_with_object({}) { |source, output| output[source[:name]] = source[:reader_name] }.merge(ITAM_LOOKUP_READER_NAME)
  LOOKUP_SOURCE_FOR_BUSINESS_WS = LOOKUP_SOURCE.reject { |source| source[:name] == :cab }
  GLOBAL_WORKSPACE_EXCLUDED_SOURCES = [:service_item, :service_catalog_shared_fields].freeze

  DROP_DOWN_EXCLUDE_FIELDS = %w[default_agent default_group default_department default_change_window custom_multi_select_dropdown custom_multi_lookup custom_lookup]

  DEFAULT_REQ_DD = %w[language time_zone]

  TPCR_CUSTOM_DD = %w[nested_field custom_dropdown]

  META_LOOKUP_FIELDS = %w(bo_updated_by bo_created_by)

  LEGO_MODULE_NAME_URL = LEGO_CONFIG["lego_url"] + '/%{lego_entity_id}/integrations?include=analytics'

  NESTED_FIELD = 'nested_field'

  CONTACTS_FIELD_TYPE = [:default_language, :default_time_zone, :custom_dropdown]

  FIELD_OPTIONS_FIELD_TYPE = {
      auto_complete: 1,
      drop_down: 2,
      dependent_dd: 3,
      category_dep_dd: 4
  }

  CUSTOM_OBJECT_LIMIT = 225 # custom objects limit per account
  FILTERABLE_FIELD_LIMIT = 30 # overall filterable custom fields limit per custom object
  BO_DEFAUT_FIELD_LIMIT = 5

  BO_CUSTOM_FIELDS_TYPES = [
    { field_type: :TEXT, limit: 25, name: "Text" },
    { field_type: :PARAGRAPH, limit: 15, name: "Paragraph"  },
    { field_type: :NUMBER, limit: 25, name: "Number" },
    { field_type: :RELATIONSHIP, limit: 24, name: "Lookup" },
    { field_type: :AUTO_COMPLETE, limit: 24, name: "Dropdown" },
    { field_type: :SECTION, limit: 10, name: "Dropdown" },
    { field_type: :DATE_TIME, limit: 10, name: "Date-Time" },
    { field_type: :DATE, limit: 10, name: "Date" }
  ]

  BO_CUSTOM_FIELD_LIMIT = {}.tap { |h| BO_CUSTOM_FIELDS_TYPES.each { |f| h[f[:field_type]] = f[:limit] } }

  CUSTOM_FIELD_TYPE_NAMES = {}.tap { |h| BO_CUSTOM_FIELDS_TYPES.each { |f| h[f[:field_type]] = f[:name] } }

  FIELD_TYPE_BY_NAME = FIELD_OPTIONS_FIELD_TYPE.invert

  IMPORT_ERROR_HEADERS = ['Row Index', 'Field Name', 'Error']

  PREFIX_START_NUM = 10
  DEFAULT_FRESH_ID = 0
  RECORD_PAGE_COUNT = 50
  LOOP_NODE_MAX_RECORD = 50
  LEGO_MAX_PAGE_SIZE = 100
  BO_MULTI_SELECT_MAX_VALUES = RECORD_PAGE_COUNT
  IM_RECORD_PAGE_SIZE = 100

  MAX_ALLOWED_IMPORT = 5
  MAX_ALLOWED_IMPORT_RECORDS = 5000
  TEXT_FIELD_LIMIT = 256
  NUMBER_FIELD_LIMIT = 16

  SB_DISPLAY_ID_START_NUM = 1000000000
  PROD_DISPLAY_ID_START_NUM = 0

  FIELD_OPTION_KEYS = %w[field_type field_id source_id catalog_item_id custom_object_id lego_related_object_type _primary]

  META_FIELDS = [{
          name: 'bo_created_by', label: 'Created By', required: true, type: FIELD_TYPES[:auto_complete],
          filterable: true, visible: false, editable: false, searchable: true, deleted: false,
          field_options: { field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete], source_id: LOOKUP_ID_BY_NAME[:requester] }
      }, {
          name: 'bo_updated_by', label: 'Updated By', required: true, type: FIELD_TYPES[:auto_complete],
          filterable: true, visible: false,  editable: true, searchable: true, deleted: false,
          field_options: { field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete], source_id: LOOKUP_ID_BY_NAME[:requester] }
      }, {
          name: 'bo_created_at', label: 'Created At', required: true, type: FIELD_TYPES[:date_time],
          filterable: true, visible: false,  editable: false, searchable: true, deleted: false
      }, {
          name: 'bo_updated_at', label: 'Updated At', required: true, type: FIELD_TYPES[:date_time],
          filterable: true, visible: false, editable: true, searchable: true, deleted: false
      }, {
           name:'bo_display_id', label: 'Record ID', required: true, type: FIELD_TYPES[:number],
           filterable: true, visible: false, editable: true, searchable: true, deleted: false
      }
  ]


  DEPENDENT_SUB_FIELDS = [
    {
      name: '', label: '', type: FIELD_TYPES[:auto_complete],
      filterable: true, visible: true, editable: true, searchable: true, deleted: false
    },
    {
      name: '', label: '', type: FIELD_TYPES[:auto_complete],
      filterable: true, visible: true, editable: true, searchable: true, deleted: false, required: false
    },
    {
      name: '', label: '', type: FIELD_TYPES[:auto_complete],
      filterable: true, visible: true, editable: true, searchable: true, deleted: false, required: false
    }
  ]
  OBJECT_PERMITTED_VALUES = [:title, :description, :fields, :records, :created_at, :updated_at, form_options: {}]

  ASSET_DEFAULT_FIELDS = {
    id: {type: 'NUMBER', field_options: {}},
    name: {type: 'TEXT', field_options: {}},
    asset_tag: {type: 'TEXT', field_options: {}},
    ci_type_id: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:drop_down].to_s, source_id: DD_SOURCE_ID_BY_NAME['ticket'].to_s}, meta: {source_name: 'ticket', is_custom: false}},
    impact: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:drop_down].to_s, source_id: DD_SOURCE_ID_BY_NAME['ticket'].to_s}, meta: {source_name: 'ticket', is_custom: false}},
    description: {type: 'TEXT', field_options: {}},
    location_id: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s, source_id: LOOKUP_ID_BY_NAME[:location].to_s}, meta: {source_name: 'location', is_custom: false}},
    department_id: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s, source_id: LOOKUP_ID_BY_NAME[:department].to_s}, meta: {source_name: 'department', is_custom: false}},
    agent_id: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s, source_id: LOOKUP_ID_BY_NAME[:agent].to_s}, meta: {source_name: 'agent', is_custom: false}},
    user_id: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s, source_id: LOOKUP_ID_BY_NAME[:requester].to_s}, meta: {source_name: 'requester', is_custom: false}},
    group_id: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s, source_id: LOOKUP_ID_BY_NAME[:group].to_s}, meta: {source_name: 'group', is_custom: false}},
    end_of_life: {type: 'DATE', field_options: {}},
    custom_fields: {type: 'HASH', field_options: {}},
    source_account_id: {type: 'TEXT', field_options: {}}
  }

  INVENTORY_DEFAULT_FIELDS = {
    id: {type: 'NUMBER', field_options: {}},
    asset_name: {type: 'TEXT', field_options: {}},
    resource_name: {type: 'TEXT', field_options: {}},
    device_name: {type: 'TEXT', field_options: {}},
    impact: {type: 'DROPDOWN', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:drop_down].to_s, source_id: DD_SOURCE_ID_BY_NAME['ticket'].to_s}},
    device_type: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:drop_down].to_s, source_id: DD_SOURCE_ID_BY_NAME['ticket'].to_s}},
    virtual_subtype: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:drop_down].to_s, source_id: DD_SOURCE_ID_BY_NAME['ticket'].to_s}},
    physical_subtype: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s, source_id: CUSTOM_LOOKUP_SOURCE_FOR_ITAM[:physical_subtype].to_s}},
    asset_type: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s, source_id: CUSTOM_LOOKUP_SOURCE_FOR_ITAM[:asset_type].to_s}},
    department_id: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s, source_id: LOOKUP_ID_BY_NAME[:department].to_s}, meta: {source_name: 'department', is_custom: false}},
    agent_id: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s, source_id: LOOKUP_ID_BY_NAME[:agent].to_s}, meta: {source_name: 'agent', is_custom: false}},
    user_id: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s, source_id: LOOKUP_ID_BY_NAME[:requester].to_s}, meta: {source_name: 'requester', is_custom: false}},
    group_id: {type: 'AUTO_COMPLETE', field_options: {field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s, source_id: LOOKUP_ID_BY_NAME[:group].to_s}, meta: {source_name: 'group', is_custom: false}}
  }

  FIELD_NAME_MAPPER = {'display_id' => 'id'}

  ASSET_PLACEHOLDER_FEILDS = {
    impact_value: :business_impact,
    ci_type_id_value: :ci_type_name,
    location_id_value: :location_name,
    department_id_value: :department_name,
    agent_id_value: :agent_name,
    managed_by_email: :managed_by_email,
    user_id_value: :user_name,
    used_by_email: :used_by_email,
    group_id_value: :group_name
  }

  ANALYTICS_DROPDOWN_NAME = {
    ticket_status: 'ticket_status',
    problem_status: 'problem_status',
    change_status: 'change_status',
    release_status: 'release_status',
    ticket_source: 'ticket_source',
    workspace: 'workspace',
    ticket: 'ticket',
    itil_pcr: 'itil_pcr',
    catalog_item: 'catalog_item',
    default_category: 'default_category'
  }

  LEGO_DATE_TIME_FORMAT = '%Y-%m-%dT%H:%M:%SZ'
  DEFAULT_ORDER_TYPE = 'desc'
end
