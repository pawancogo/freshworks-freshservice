# frozen_string_literal: true

module PirSharersConstants
  # Selective rendering fields for PIR sharers
  USER_FIELDS = {
    id: :id,
    name: :name,
    email: :email,
    avatar_url: :avatar_url,
    agent: :helpdesk_agent
  }.freeze

  # Allowed fields for 'fields' parameter in Index API
  ALLOWED_FIELDS = USER_FIELDS.keys.map(&:to_s).freeze

  # Allowed order_by values
  ALLOWED_ORDER_BY = %w[agent updated_at].freeze
  ORDER_BY_AGENT = 'agent'.freeze

  # Default ordering
  DEFAULT_ORDER_FIELD = 'updated_at'.freeze
  DEFAULT_ORDER_DIRECTION = 'desc'.freeze

  # Table/column names for queries
  USERS_TABLE = 'users'.freeze
  SHARERS_TABLE = 'itil_sharers'.freeze

  # Search query template
  SEARCH_QUERY = "coalesce(concat(users.name,' ',users.string_uc02), users.name) LIKE ? OR users.email LIKE ?".freeze

  # Filter for active users (not deleted, not blocked)
  ACTIVE_USERS_FILTER = 'users.deleted = false AND users.blocked = false'.freeze

  # Limits
  MAX_SHARERS_PER_CALL = 50
  MAX_SHARERS_PER_PIR = 3000
end
