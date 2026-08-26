# frozen_string_literal: true

module Itil
  module ApiChangeTemplateConstants
    COMMON_FIELDS = %w(format version)
    INDEX_FIELDS = %w(template_ids use_limit) | COMMON_FIELDS
    SEARCH_FIELDS = %w(q) | COMMON_FIELDS
    INCLUDE_FIELD = %w(include)
    INCLUDE_OPTIONS = %w(planning_fields)
  end
end
