# frozen_string_literal: true
module DebugLogsConstants
  FILTER_MAP = {
    action_epoch: 'payload.action_epoch',
    cursor: :cursor,
    ip: 'payload.event_info.ip_address',
    search: :search,
    sort_by: :sort_direction,
    actor_id: 'payload.actor.id',
    actor_name: 'payload.actor.name',
    actor_type: 'payload.actor.type',
    model_code: 'payload.model_properties.code',
    model_event: 'payload.model_properties.event',
    model_id: 'payload.model_properties.id',
    model_name: 'payload.model_properties.name',
    model_type: 'payload.model_properties.model',
    workspace_id: 'payload.model_properties.workspace_id'
  }.freeze
  DEFAULT_INDEX_FIELDS = ApiConstants::DEFAULT_INDEX_FIELDS.dup.freeze
  PER_PAGE = 30
  UNUSED_HAYSTACK_KEYS = %w(__message ts account_id payload_type).freeze
  PERMITTED_PARAMS = %w(action_epoch cursor ip search sort_by actor_id actor_name actor_type model_code model_event model_id model_name model_type workspace_id).freeze
end.freeze
