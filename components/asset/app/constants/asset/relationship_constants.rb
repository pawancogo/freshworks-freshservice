# frozen_string_literal: true
module Asset::RelationshipConstants
  MAX_RELATIONSHIPS_PER_LEVEL = 1000
  MINIMUM_LEVEL = 2
  DEFAULT_ORDER_BY = :id
  DEFAULT_ORDER_TYPE = :desc
  RELATIONSHIPS_INDEX_FIELDS_PRIVATE = %w(module_name level)
  DEFAULT_EXCLUDED_FIELDS_PRIVATE = %w(per_page page order_by order_type)
  RELATIONSHIPS_DELETE_FIELD = 'ids'
  MAX_BULK_ITEMS = 100
  NODE_KLASS_BY_MODULE_NAME = {
    assets: Cmdb::ConfigItem,
    requesters: User,
    agents: Agent,
    departments: Itil::Department,
    softwares: Cmdb::Application,
  }

  NODE_MODULE_NAME_BY_KLASS = NODE_KLASS_BY_MODULE_NAME.map { |k, v| [v, k&.to_s&.singularize&.to_sym] }.to_h

  NODE_TABLE_BY_MODULE_NAME = {
    assets: 'cmdb_config_items',
    requesters: 'users',
    agents: 'agents',
    departments: 'itil_departments',
    applications: 'cmdb_applications'
  }

  MODULES_WITH_ALT_ASSOCIATION_NAME = {
    assets: 'config_items',
    applications: 'cmdb_applications',
    services: 'config_items'
  }.freeze

  NODE_TYPE_TO_ACCOUNT_ASSOCIATION_NAME = {
    assets: 'config_items',
    requesters: 'all_contacts',
    agents: 'all_agents',
    departments: 'departments',
    applications: 'cmdb_applications'
  }

  FETCH_NODES_ALLOWED_OPTIONS = %w(assets requesters agents departments applications)
  FETCH_NODES_PARAMS = %w(module_name ci_type_id status option per_page page)
  UPSTREAM_DB_CONDITION = '(secondary_type = ? AND secondary_id in (?))'
  DOWNSTREAM_DB_CONDITION = '(primary_type = ? AND primary_id in (?))'
  RELATIONSHIP_CREATE_MODULES = %w(asset department agent requester software)
  MAX_LIST_SIZE_IN_NODE_DETAIL = 100
  RELATIONSHIPS_PUBLIC_CREATE_FIELDS = [:primary_id, :primary_type, :secondary_id, :secondary_type, :relationship_type_id]
  PUBLIC_CREATE_FIELD_MAPPING = { relationship_type_id: :relationship_id}

  # Constants belongs to Private API
  RELATIONSHIPS_PRIVATE_CREATE_FIELDS = [:node_type, :node_id, :primary_id, :primary_type, relationship_type: [:id, :stream]]
  RELATIONSHIPS_STREAM = %w(up down)
  CREATE_FIELD_MAPPING = { node_id: :secondary_id, node_type: :secondary_type }
  RELATIONSHIP_CREATE_NESTED_FIELD = :relationship_type
  CREATE_NESTED_FIELD_MAPPING = { id: :relationship_id }
  MODEL_FIELD_TO_PRIVATE_PARAM_FIELD = { primary_id: :node_id }
  ERROR_MESSAGE_KEY_N_PLACEHOLDER = {
    asset: { key: :inaccessible_or_invalid_config_item, placeholder: :config_item },
    agent: { key: :invalid_agent, placeholder: :agent },
    department: { key: :invalid_department, placeholder: :department },
    requester: { key: :invalid_requester, placeholder: :requester },
    software: { key: :invalid_software, placeholder: :software }
  }

  # Device42 channel API max relationships per page
  MAX_RELATIONSHIPS_PER_PAGE = 1000

  CI_RELATIONSHIPS_INDEX_ACCOUNT_DELETED_ID = 'idx_acc_id_del_id_desc'
end
