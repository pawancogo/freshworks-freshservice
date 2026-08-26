# frozen_string_literal: true
module Workflow::TransactionalViewConstants
  TABLE_VIEW_COLUMNS = [
    {name: :ts, label: 'js_translations.workflow_apps.time', position: 1, selected: true, sortable: true, fixed: true},
    {name: :source, label: 'js_translations.workflow_apps.source', position: 2, selected: true, sortable: false},
    {name: :source_type, label: 'js_translations.workflow_apps.type', position: 3, selected: true, sortable: false},
    {name: :workflow_id, label: 'js_translations.workflow_apps.workflow_id', position: 4, selected: true, sortable: false},
    {name: :workflow_title, label: 'js_translations.workflow_apps.workflow_title', position: 5, selected: true, sortable: false},
    {name: :status, label:  'js_translations.workflow_apps.status', position: 6, selected: true, sortable: false},
    {name: :node_details, label: 'js_translations.workflow_apps.node_details', position: 7, selected: true, sortable: false},
    {name: :node_label, label: 'js_translations.workflow_apps.node_label', position: 8, selected: true, sortable: false},
    {name: :id, label: 'js_translations.workflow_apps.id', position: 9, selected: true, sortable: false},
    {name: :message, label: 'js_translations.workflow_apps.message', position: 10, selected: true, sortable: false},
    {name: :node_type, label: 'js_translations.workflow_apps.node_type', position: 11, selected: true, sortable: false}
  ]

  TABLE_COLUMN_LIMITS = TABLE_VIEW_COLUMNS.size

  FILTER_TYPE_ID = 8

  WF_TABLE_VIEW_COLUMNS = TABLE_VIEW_COLUMNS.each_with_object([]) { |col, res| res.push(col[:name].to_s) }

  DEFAULT_VIEW_COLUMNS = TABLE_VIEW_COLUMNS.each_with_object([]) { |col, res| res.push(col[:name]) } | [:node_context_data]

  WF_LOG_LIST_FIELDS = [:name, :position, :label, :selected, :sortable, :order, :fixed]

  DEFAULT_COLUMN_CONFIG = {}.tap { |h| TABLE_VIEW_COLUMNS.each { |e| h[e[:name].to_s] = e[:position] } }

  FILTER_PARAMS_LIST = %w(workflow_id workflow_title workflow_type node_label source source_type message status id node_details node_type)

  LOG_STATUS_LIST = %w(success failure completed_with_errors)

  SOURCE_TYPE_LIST = %w(ticket problem change release configitem ittask applicationuser)

  MSP_SOURCE_TYPE_LIST = %w(ticket ittask)

  NODE_TYPE_LIST = %w(orchestration webrequest expression condition timer action)

  TEXT_INPUT_FIELDS = %w(source id workflow_id workflow_title node_details node_label)

  DATE_FORMAT = '%Y-%m-%dT%H:%M:%S.%LZ'

  BUSINESS_AGENT_SOURCE_TYPE_LIST = %w(ticket ittask)

  NODE_TYPES = NODE_TYPE_LIST.each_with_object({}) { |i, h| h[i] = i }.deep_symbolize_keys

  def self.source_type_list
    if User.current&.business_agent?
      BUSINESS_AGENT_SOURCE_TYPE_LIST
    elsif !Workspace.current.itil_enabled?
      BUSINESS_AGENT_SOURCE_TYPE_LIST
    else
      "WorkspaceStrategies::Helpers::Workflow::#{Account.current.mode.to_s.camelize}::BaseConfiguration".constantize.fetch('source_type_list')
    end
  end
end
