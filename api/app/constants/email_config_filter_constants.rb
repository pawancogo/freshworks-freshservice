# frozen_string_literal: true

module EmailConfigFilterConstants
  extend self

  MODEL_NAME = 'EmailConfig'
  TABLE_NAME = 'email_configs'
  OPERATORS_LIST = %w(is).freeze
  CONDITION_TYPES = %w(primary_role active).freeze
  BOOLEAN_SUPPORTED_CONDITIONS = %w(primary_role active).freeze
  DEFAULT_FILTER = [].freeze
  DEFAULT_ORDER = { 'to_email' => 'asc' }.freeze
  PER_PAGE_LIMIT = 500

  DEFAULT_COLUMN_NAME_BY_CONTAINER = {
    active: :boolean,
    primary_role: :boolean
  }.freeze
end
