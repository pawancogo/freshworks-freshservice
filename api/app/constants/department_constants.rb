# frozen_string_literal: true
module DepartmentConstants
  VALIDATABLE_DELEGATOR_ATTRIBUTES = %w(custom_field).freeze
  FIELD_MAPPINGS = {custom_field: :custom_fields,head_id: :head_user_id,domain_names: :domains}.freeze
  CONCAT_FIELDS = [:domain_names].freeze
  INDEX_FIELDS = %w(query workspace_id ids).freeze
end