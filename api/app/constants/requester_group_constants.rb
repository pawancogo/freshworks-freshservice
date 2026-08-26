# frozen_string_literal: true

module RequesterGroupConstants
  FIELDS = %w(name description workspace_id)
  ATTRIBUTES_TO_BE_STRIPPED = %w(name)
  REQUESTER_GROUP_TYPES = { manual: 'manual', condition: 'rule_based' }
  ORDER_BY_FIELDS = %w(name).freeze
  DEFAULT_ORDER_TYPE = :asc
end
