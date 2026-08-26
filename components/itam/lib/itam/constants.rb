# frozen_string_literal: true
module Itam
  module Constants
    extend self

    CI_CATEGORIES = %w(asset device resource business_service) # this constant is used in TPCR workflows
    ITAM_FIELD_TYPES_WITH_CUSTOM_OPTIONS = %w(asset_type physical_subtype)
    QUERY_FIELD_NAME_VS_CI_TYPE_MAPPING = {
      'asset_ids' => :assets,
      'businessapp_ids' => :business_services,
      'device_ids' => :devices,
      'resource_ids' => :resources,
      'software_ids' => :softwares
    }.freeze

    CI_CATEGORY_VS_QUERY_FIELD_NAME_MAPPING = QUERY_FIELD_NAME_VS_CI_TYPE_MAPPING.invert.freeze
    ALLOWED_ITAM_QUERY_FIELD_NAMES = QUERY_FIELD_NAME_VS_CI_TYPE_MAPPING.keys.freeze
    ALLOWED_QUERY_FIELD_NAMES_CONTRACTS = ALLOWED_ITAM_QUERY_FIELD_NAMES - ['businessapp_ids']
    ALLOWED_DISASSICIATE_FIELDS = [:itam_cmdb_request_id].freeze
    ALLOWED_FIND_REPLACEMENT_FIELDS = [:search_term].freeze
    CONFIG_ITEM_TYPES = [
      %w[devices device_id devices name],
      %w[resources id resources resource_name],
      %w[assets asset_id assets name],
      %w[business_services businessapp_id businessapps name],
      %w[softwares id softwares name]
    ].freeze

    ID_FIELDS_BY_CONFIG_ITEM_TYPES = CONFIG_ITEM_TYPES.each_with_object({}) { |i, r| r[i[0].to_sym] = i[1] }.with_indifferent_access.freeze
    NAME_FIELDS_BY_CONFIG_ITEM_TYPES = CONFIG_ITEM_TYPES.each_with_object({}) { |i, r| r[i[0].to_sym] = i[3] }.with_indifferent_access.freeze
    CONFIG_ITEM_TYPES_ID_FIELDS = CONFIG_ITEM_TYPES.map { |i| i[1].to_sym }.freeze
    API_KEYS_BY_CONFIG_ITEM_NAMES = CONFIG_ITEM_TYPES.each_with_object({}) { |i, r| r[i[0].to_sym] = i[2] }.with_indifferent_access.freeze
    CONFIG_ITEM_NAMES_BY_API_KEYS = API_KEYS_BY_CONFIG_ITEM_NAMES.invert.with_indifferent_access.freeze
    CONFIG_ITEM_TYPES_API_KEYS = CONFIG_ITEM_TYPES.map { |i| i[2] }.freeze
    CONFIG_ITEM_TYPE_NAMES = CONFIG_ITEM_TYPES.map { |i| i[0].to_sym }.freeze
    TYPE_ID_FIELDS_BY_CONFIG_ITEM_TYPES = Itam::Cmdb::Request::ITEM_TYPE.keys.index_with { |type| (type == :business_services) ? 'application_type_id' : 'type_id' }.freeze
    BASIC_CI_FIELDS = %w[name user_id department_id location_id agent_id group_id impact].freeze
    SOFTWARE_FIELDS = %w[software_type].freeze

    BASE_FIELDS_FULFILL_DEVICE = %w(device_ids requested_item_id).freeze
    DEVICE_FIELDS_FULFILL_DEVICE = %w(state department_id user_id).freeze
    BASE_FIELDS_FULFILL_SOFTWARE = %W(software_id requested_item_id)
    REQUESTED_ITEM_FIELDS_FULFILL = %w(stage).freeze

    CI_STATES = {
      1 => 'In Use',
      2 => 'Missing',
      3 => 'In Transit',
      4 => 'In Stock',
      5 => 'Retired',
      6 => 'Reserved',
      7 => 'Disposed'
    }

    ASSOCIATED_CONFIG_ITEM_TYPES = {
      cis: %w[assets devices resources],
      services: %w[business_services],
      softwares: %w[softwares],
    }.with_indifferent_access.freeze

    ASSOCIATED_FS_ENTITIES = [
      [:user_id, :users, 'User'],
      [:department_id, :departments, 'Itil::Department'],
      [:location_id, :locations, 'Cmdb::Location'],
      [:agent_id, :agents, 'User'],
      [:group_id, :groups, 'Group']
  ].freeze

    ENTITY_TYPES = {
      vendor: 1,
      software_component: 2,
      hardware_model: 3,
      physical_subtype: 4
    }.freeze

    BUSINESS_SERVICE_HEALTH_STATUSES = {
      needs_attention: 250,
      operational: 50,
    }.freeze

    ASSOCIATED_FS_ENTITIES_TYPE_BY_ID = ASSOCIATED_FS_ENTITIES.each_with_object({}) do |(id, type, _model), hash|
      hash[id] = type
    end.with_indifferent_access.freeze

    ASSOCIATED_FS_ENTITIES_MODEL_BY_TYPE = ASSOCIATED_FS_ENTITIES.each_with_object({}) do |(_id, type, model), hash|
      hash[type] = model
    end.with_indifferent_access.freeze

    IMPACTED_SERVICES_APPLICABLE_TYPES = %w(businessapp)
    DEFAULT_SERVICE_IMPACTS_LEVEL = 1
    DEFAULT_PAGINATE_OPTIONS = {
      per_page: 1000,
      page: 1
    }.freeze
    SORT_ORDER_OPTIONS = {
      asc: 'asc',
      desc: 'desc'
    }.freeze
    MAX_IMPACTED_SERVICES_PER_CHANGE = 200
    MAX_IMPACTED_SERVICES_PER_INCIDENT = 120

    D42_MODEL_VALIDATIONS = {
      hardware_model: {
        reader_class: 'Itam::Services::Cmdb::HardwareModelsReader',
        response_key: 'hardware_models',
        id_key: 'hardware_id',
        model_name: 'Hardware Model'
      },
      part_model: {
        reader_class: 'Itam::Services::Cmdb::PartModelsReader',
        response_key: 'partmodels',
        id_key: 'partmodel_id',
        model_name: 'Part Model'
      },
      software_component: {
        reader_class: 'Itam::Services::Cmdb::SoftwareComponentsReader',
        response_key: 'software',
        id_key: 'id',
        model_name: 'Software Component'
      }
    }.freeze

    IMPACT_FIELD_CHOICES = [{"id" => 'low', 'value' => 'Low'}, {"id" => 'medium', 'value' => 'Medium'}, {"id" => 'high', 'value' => 'High'}].freeze
    IMPACT_CHOICES_BY_ENUM = {
      1 => 'low',
      2 => 'medium',
      3 => 'high'
    }.freeze

    DEVICE_VIRTUAL_SUBTYPES = [
      {id: 1, value: 'Internal VM'},
      {id: 2, value: 'Amazon EC2 Instance'},
      {id: 3, value: 'Azure Cloud Service'},
      {id: 4, value: 'Azure SQL Server'},
      {id: 5, value: 'Azure Storage'},
      {id: 6, value: 'Other'},
      {id: 7, value: 'Outscale Instance'},
      {id: 8, value: 'Linode Instance'},
      {id: 9, value: 'DigitalOcean Instance'},
      {id: 10, value: 'Azure Virtual Machine'},
      {id: 11, value: 'VMWare'},
      {id: 12, value: 'Citrix/Xen'},
      {id: 13, value: 'KVM'},
      {id: 14, value: 'Hyper-V'},
      {id: 15, value: 'Docker Container'},
      {id: 16, value: 'LXC Container'},
      {id: 17, value: 'Rackspace VM'},
      {id: 18, value: 'Softlayer VM'},
      {id: 19, value: 'QEMU'},
      {id: 20, value: 'Joyent Instance'},
      {id: 21, value: 'VirtualBox'},
      {id: 22, value: 'Oracle VM'},
      {id: 23, value: 'OpenStack'},
      {id: 24, value: 'Xen'},
      {id: 25, value: 'LPAR'},
      {id: 26, value: 'GCE'},
      {id: 27, value: 'Amazon Service'},
      {id: 28, value: 'Context'},
      {id: 29, value: 'Alibaba Cloud Instance'},
      {id: 30, value: 'Oracle Cloud Instance'},
      {id: 31, value: 'Kubernetes Container'},
      {id: 32, value: 'AIX VIOS'},
      {id: 33, value: 'Nutanix AHV'}].deep_freeze

    DEVICE_TYPES = [
      {id: 1, value: 'Unknown'},
      {id: 2, value: 'Physical'},
      {id: 3, value: 'Virtual'},
      {id: 4, value: 'Cluster'}
    ].deep_freeze

    DEVICE_TYPES_VALUE_BY_ID = DEVICE_TYPES.map { |type| [ type[:id], type[:value] ] }.to_h

    # Workflow's reader node related constants - start
    SUPPORTED_READER_FIELDS_BY_CI_CATEGORY = {
         asset: %w(asset_name asset_type user_id agent_id department_id group_id),
         device: %w(device_name device_type physical_subtype virtual_subtype user_id agent_id department_id group_id),
         resource: %w(resource_name user_id agent_id department_id group_id)
    }

    READER_FIELDS_WITH_STATIC_CHOICES = %w(device_type virtual_subtype)

    READER_ENTITY_TO_CI_CATEGORY = {
      inventory_assets: :asset,
      inventory_devices: :device,
      inventory_resources: :resource
    }

    READER_ENTITY_TYPE_TO_READER_CLASS = {
      inventory_assets: 'Itam::Services::Cmdb::AssetsReader',
      inventory_devices: 'Itam::Services::Cmdb::DevicesReader',
      inventory_resources: 'Itam::Services::Cmdb::ResourcesReader'
    }

    REQUIRED_RESPONSE_KEYS_FOR_WORKFLOW_READER = { # these are d42 api response keys
      inventory_assets: %w(asset_id name impact type type_id user_id agent_id department_id group_id),
      inventory_devices: %w(device_id name impact type type_id physicalsubtype_id virtualsubtype_id virtualsubtype physicalsubtype user_id agent_id department_id group_id),
      inventory_resources: %w(id resource_name impact user_id agent_id department_id group_id)
    }

    READER_DATA_ENRICHER = {
      'group_id' => { acc_association: :groups, columns: {'group_id_value' => 'name' } }, # columns: { 'reader_placeholder_value' => 'object's method/attribute'}
      'department_id' => { acc_association: :departments, columns: {'department_id_value' => 'name' } },
      'user_id' => { acc_association: :users, columns: {'user_id_value' => 'deactivated_name', 'used_by_email' => 'email' } },
      'agent_id' => { acc_association: :users, columns: {'agent_id_value' => 'deactivated_name', 'managed_by_email' => 'email' } }
    }

    INTERNAL_FILTER_KEY_TO_REMOTE_FILTER_MAPPING = { # keys are stored in DB, values are the one d42 supports in filter
      asset: {'asset_type_id' => 'type_id' },
      device: {'device_type_id' => 'type_id'},
      resource: { 'name' => 'resource_name'}
    }

    RESPONSE_KEYS_TO_INTERNAL_FIELD_MAP = {
      asset: { 'type' => 'asset_type_id_value', 'type_id' => 'asset_type_id', 'asset_id' => 'id' },
      device: { 'type' => 'device_type_id_value', 'type_id' => 'device_type_id', 'device_id' => 'id', 'physicalsubtype' => 'physicalsubtype_id_value', 'virtualsubtype' => 'virtualsubtype_id_value' },
      resource: { 'resource_name' => 'name' }
    }

    INTERNAL_FILTER_KEYS_WITH_INT_TYPE = %w(id asset_type_id device_type_id group_id agent_id user_id department_id virtualsubtype_id physicalsubtype_id)

    SORT_BY_MAPPING = {
      'created_at' => 'first_added',
      'updated_at' => 'last_edited'
    }
    # Workflow's reader node related constants - end
    WAAS_ENTITIES = [
      { id: 'asset', label: 'Assets' },
      { id: 'device', label: 'Devices' },
      { id: 'resource', label: 'Resources' }
    ].freeze

    ITAM_PAYLOAD_TYPES = %w[d42_device_destroy d42_asset_destroy d42_resource_destroy d42_businessservice_destroy d42_part_destroy d42_device_archive d42_resource_archive d42_device_archive_destroy d42_resource_archive_destroy d42_archive_destroy d42_organisation_update].freeze
  end
end
