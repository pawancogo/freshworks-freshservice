# frozen_string_literal: true
module ItilWebhook
  module Constants
    PAYLOAD_TYPES = {
      ticket_create: 0,
      ticket_update: 1,
      problem_create: 2,
      problem_update: 3,
      change_create: 4,
      change_update: 5,
      note_create: 6
    }.freeze

    PAYLOAD_SUBTYPES = {
      ticket: 0,
      problem: 1,
      change: 2
    }.freeze

    MAX_SUBSCRIPTIONS_PER_MODULE = 25
    ALLOWED_EVENT_TYPE = PAYLOAD_TYPES.keys.map(&:to_s).freeze
    ALLOWED_EVENT_SUBTYPE = PAYLOAD_SUBTYPES.keys.map(&:to_s).freeze

    SUBSCRIPTION_ENDPOINT = '/api/v1/webhooks'
    DISPATCHER_RULE_ENDPOINT = '/api/v1/dispatcher/mapping'

    SERVICE_NAME = 'freshservice'
    SOURCE_NAME = 'freshservice-v2'

    ALLOWED_KEYS = %w[id subscription_url payload_type payload_subtype secret].freeze +
      ApiConstants::DEFAULT_INDEX_FIELDS + ApiConstants::WORKSPACE_FIELD
  end
end
