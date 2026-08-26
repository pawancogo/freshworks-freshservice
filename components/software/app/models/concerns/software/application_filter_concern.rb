# frozen_string_literal: true
module Software::ApplicationFilterConcern
  extend ActiveSupport::Concern

  DEFAULT_FILTER_COLUMNS = {
    manufacturer_id:    {container: :numeric_delimited},
    status_id:          {container: :numeric_delimited},
    category_id:        {container: :numeric_delimited},
    user_id:            {container: :numeric_delimited},
    created_at:         {container: :time},
    updated_at:         {container: :time},
    source:          {container: :numeric_delimited},
    application_type:   {container: :numeric_delimited}
  }

  DEFAULT_APPLICATION_FILTERS = {
    "managed" => [
      {
      "condition" => "status_id",
      "operator" => :is,
      "value" => Cmdb::Application::STATUS_CODES.key(:managed)
      }
    ],
    "ignored" => [
      {
      "condition" => "status_id",
      "operator" => :is,
      "value" => Cmdb::Application::STATUS_CODES.key(:ignored)
      }
    ],
    "restricted" => [
      {
      "condition" => "status_id",
      "operator" => :is,
      "value" => Cmdb::Application::STATUS_CODES.key(:restricted)
      }
    ],
    "discovered" => [
      {
      "condition" => "status_id",
      "operator" => :is,
      "value" => Cmdb::Application::STATUS_CODES.key(:discovered)
      }
    ],
    "disabled" => [
      {
      "condition" => "status_id",
      "operator" => :is,
      "value" => Cmdb::Application::STATUS_CODES.key(:disabled)
      }
    ],
    "in_review" => [
      {
      "condition" => "status_id",
      "operator" => :is,
      "value" => Cmdb::Application::STATUS_CODES.key(:in_review)
      }
    ]

  }.deep_freeze

  FILTER_JOIN_TABLES = {
    source_id: [:cmdb_source_mappings]
  }.deep_freeze

  JOIN_INFO = {
    category: {
      table_name: 'cmdb_application_categories',
      join_col: 'category_id',
      join_type: 'LEFT'
    },
    manufacturer: {
      table_name: 'itil_vendors',
      join_col: 'manufacturer_id',
      join_type: 'LEFT'
    },
    cmdb_application_field_data: {
      table_name: 'cmdb_application_field_data',
      base_join_col: 'id',
      target_join_col: 'application_id',
      join_type: 'LEFT'
    },
    workspace_id: {
      table_name: 'workspaces',
      join_col: 'workspace_id',
      target_join_col: 'display_id',
      join_type: 'LEFT'
    },
  cmdb_source_mappings: {
      table_name: 'cmdb_source_mappings',
      base_table: 'cmdb_applications',
      join_col: 'item_id',
      base_col: 'id',
      additional_condition: "cmdb_source_mappings.item_type = #{Cmdb::SourceMapping::ITEM_TYPES[:application]}",
      join_type: 'LEFT'

    },
  }.deep_freeze
end
