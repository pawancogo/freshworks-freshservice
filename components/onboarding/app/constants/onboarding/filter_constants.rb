# frozen_string_literal: true
module Onboarding
    module FilterConstants
      MODEL_NAME = 'Onboarding'
      OPEN = [1, 3]
      CANCELLED = 2
      CLOSED = 4
      
      QUERY_HASH_CONDITION_TYPES = %w(default custom_field)
  
      OPERATORS_LIST = %w(is is_in is_greater_than due_by_op in_the_last in_the_next)
  
      TIME_RANGE_SUPPORTED_OPERATOR = 'is_greater_than'
  
      TIME_RANGE_CONTAINER = 'time'
  
      TIME_RANGE_SUPPORTED_DEFAULT_FIELDS = %w(created_at)
  
      ARRAY_SUPPORTED_OPERATORS = %w(is_in)
  
      FILTER_PERMITTED_FIELDS = %i(name order_by order_type visibility query_hash )
  
      FILTER_ALL_PARENT_TYPES = 0

      def excluded_conditions
        @excluded_conditions ||= %w(deleted).freeze
      end
    end
  end
  
