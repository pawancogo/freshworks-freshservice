# frozen_string_literal: true

module Support
  module V2
    module PostIncidentReportConstants
      # Action names
      ACTION_INDEX = 'index'
      ACTION_SHOW = 'show'

      # Order type values
      ORDER_TYPE_ASC = 'asc'
      ORDER_TYPE_DESC = 'desc'
      VALID_ORDER_TYPES = [ORDER_TYPE_ASC, ORDER_TYPE_DESC].freeze

      # Error field names
      ERROR_FIELD_INVALID_FILTER = 'Invalid filter'
      ERROR_FIELD_INVALID_ORDER_BY = 'Invalid order_by'
      ERROR_FIELD_INVALID_ORDER_TYPE = 'Invalid order_type'
      ERROR_FIELD_INVALID_PAGE = 'Invalid page'
      ERROR_FIELD_INVALID_PER_PAGE = 'Invalid per_page'
      ERROR_FIELD_INVALID_ID = 'Invalid id'
      ERROR_FIELD_MISSING_REQUIRED_PARAMETER = 'Missing required parameter'

      # Error messages
      ERROR_MESSAGE_ALLOWED_VALUES = 'Allowed values: %{values}'
      ERROR_MESSAGE_PAGE_RANGE = 'Must be between 1 and %{max}'
      ERROR_MESSAGE_PER_PAGE_RANGE = 'Must be between 1 and %{max}'
      ERROR_MESSAGE_POSITIVE_INTEGER = 'Must be a positive integer'
      ERROR_MESSAGE_ID_REQUIRED = 'id'

      # Permitted parameters
      PERMITTED_PARAMS = %i[
        page
        per_page
        filter
        order_by
        order_type
        id
      ].freeze
    end
  end
end
