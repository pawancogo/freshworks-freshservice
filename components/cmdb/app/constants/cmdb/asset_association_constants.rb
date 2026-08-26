# frozen_string_literal: true
module Cmdb::AssetAssociationConstants
  ASSET_ASSOCIATION_MODULE_TO_FILTER_ID = {
    ticket: 1,
    problem: 2,
    change: 3,
    release: 4,
    contract: 5,
    ticket_service: 6
  }.freeze

  ASSOCIATION_TYPE = %w(service)
  SERVICE_REQ_TYPE_IDENTIFIER = 'service'
  ASSETS_TO_ASSOCIATE_ORDER_BY = 'cmdb_config_items.display_id desc'
  ASSETS_TO_ASSOCIATE_PERMISSIBLE_PARAMS = [:entity, :entity_id, :display_ids_to_exclude, :asset_type_id, :user_id, :search_term, :include_meta, :page, :per_page, :cmdb_request_type].freeze
  ENTITY_TO_ACCOUNT_ASSOCIATION = {
    'ticket' => 'tickets',
    'problem' => 'problems',
    'change' => 'itil_changes',
    'release' => 'releases',
    'contract' => 'cmdb_contracts'
  }.freeze
  ASSETS_TO_ASSOCIATE_FILTERABLE_FIELDS = [:user_id, :asset_type_id, :cmdb_request_type].freeze
  MAX_ASSETS_TO_EXCLUDE = 1000
  WORKSPACE_FIELD_NAME = 'workspace_id'
  MAX_FRESHQUERY_SIZE = 8192
  MAX_PACKABLE_FRESHQUERY_SIZE = 8000 # Max Freshquery size : 8192, leaving buffer for joining characters
  MAX_FRESHQUERY_TERM_LIMIT = 255
  FIELD_MAPPING = { asset_type: :cmdb_request_type }.freeze
end
