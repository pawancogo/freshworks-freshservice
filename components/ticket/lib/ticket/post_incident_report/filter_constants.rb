# frozen_string_literal: true
module Ticket
  module PostIncidentReport
    module FilterConstants
      extend self

      MODEL_NAME = 'Helpdesk::PostIncidentReport'
      DEFAULT_VISIBLE_PIR_FILTERS = %w(all_reports).freeze

      def self.pir_default_filtering_fields
        fields = %w(state workspace_id created_at impacted_services updated_by)
        fields << 'approval_status'
        fields.freeze
      end

      PIR_FILTERING_WORKSPACE_FIELDS = %i(workspace_id).freeze

      PIR_VIEW_ONLY_TYPES = %w(count).freeze

      PIR_ORDER_BY = %w(created_at state).freeze

      AUTOCOMPLETE_LIMIT = 25

      QUERY_HASH_CONDITION_TYPES = %w(default).freeze

      OPERATORS_LIST = %w(is is_in is_greater_than due_by_op in_the_last in_the_next).freeze

      TIME_RANGE_SUPPORTED_OPERATOR = 'is_greater_than'

      TIME_RANGE_CONTAINER = 'time'

      DUE_BY_CONTAINER = 'due_by'

      TIME_RANGE_SUPPORTED_DEFAULT_FIELDS = %w(created_at).freeze

      ARRAY_SUPPORTED_OPERATORS = %w(is_in).freeze

      AUTOCOMPLETE_FIELDS = %w(impacted_services).freeze

      def self.default_field_name_with_container
        fields = [
          [:state, :dropdown],
          [:updated_by, :dropdown],
          [:workspace_id, :dropdown],
          [:created_at, :created_at],
          [:'cmdb_requests.item_id', :dropdown]
        ]
        fields << [:approval_status, :dropdown]
        fields.deep_freeze
      end

      def self.default_column_name_by_container
        Hash[default_field_name_with_container.map { |i| [i[0], i[1]] }].deep_freeze
      end

      FILTER_PERMITTED_FIELDS = %i(name order_by order_type per_page visibility group_id query_hash workspace_id).freeze

      QUERY_MAX_LENGTH = 512

      QUERY_OPERATORS = {
        ':>' => 'is_greater_than',
        ':<' => 'is_less_than',
        ':' => 'is'
      }.freeze

      # Logical operators
      LOGICAL_OPERATORS = {
        and: 'AND',
        or: 'OR'
      }.freeze

      # Common operators
      COMMON_OPERATORS = {
        is_in: 'is_in'
      }.freeze

      # Column names
      COLUMN_NAMES = {
        impacted_services: 'impacted_services',
        state: 'state',
        workspace_id: 'workspace_id',
        created_at: 'created_at',
        approval_status: 'approval_status'
      }.freeze

      # Error messages for query parsing
      QUERY_ERROR_MESSAGES = {
        invalid_format: 'Invalid query format',
        invalid_quotes: 'Query string must be enclosed in double quotes',
        invalid_field: 'Invalid field: %{field}',
        invalid_number: '%{field} must be a number',
        query_too_long: "Query string cannot exceed #{QUERY_MAX_LENGTH} characters",
        null_bytes: 'Query contains null bytes which are not allowed'
      }.freeze

      # Regex patterns for query parsing
      QUERY_PATTERNS = {
        and_split: /\s+AND\s+/,
        or_split: /\s+OR\s+/,
        operator_check: /^(AND|OR)$/i
      }.freeze

      # Date boundaries for query filtering
      DATE_BOUNDARIES = {
        min_date: '0001-01-01',
        max_date: '9999-12-31'
      }.freeze

      def rename_conditions_mapping
        @rename_conditions_mapping ||= {
          'impacted_services' => 'cmdb_requests.item_id'
        }
      end
    end
  end
end
