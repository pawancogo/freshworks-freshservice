# frozen_string_literal: true

module ListView
  module Framework
    # Shared module for normalizing advanced filter hash structure
    # Advanced filters use format: { "all": [...], "any": [...] }
    # Supports nested structures including:
    # - Grouping conditions (basic-filters, advanced-filters)
    # - Nested fields within conditions (nested_fields)
    module AdvancedFilterNormalizer
      # Grouping condition types that can contain nested all/any arrays
      GROUPING_CONDITIONS = %w[basic-filters advanced-filters].freeze

      module_function

      # Normalize advanced hash; only include 'all' / 'any' keys that are present in the payload
      # @param query_hash [Hash, String] Advanced filter hash or JSON string
      # @return [Hash] Normalized hash with only the keys that were passed
      def normalize_advanced_hash(query_hash)
        hash = query_hash.is_a?(String) ? JSON.parse(query_hash) : query_hash
        hash = hash.with_indifferent_access

        result = {}
        result['all'] = normalize_conditions_array(hash['all'] || []) if hash.key?('all')
        result['any'] = normalize_conditions_array(hash['any'] || []) if hash.key?('any')
        result
      end

      # Normalize conditions array (handle both array and single hash)
      # Recursively handles nested structures
      # @param conditions [Array, Hash, nil] Conditions to normalize
      # @return [Array] Normalized array of condition hashes
      def normalize_conditions_array(conditions)
        return [] if conditions.blank?

        Array.wrap(conditions).map do |q|
          q = q.to_unsafe_h if q.respond_to?(:to_unsafe_h)
          q = q.transform_keys(&:to_s)

          # Handle grouping conditions (basic-filters, advanced-filters)
          if grouping_condition?(q)
            normalize_grouping_condition(q)
          # Handle conditions with nested_fields
          elsif q['nested_fields'].present?
            normalize_condition_with_nested_fields(q)
          else
            q
          end
        end
      end

      # Check if condition is a grouping type (basic-filters, advanced-filters)
      # @param condition [Hash] Condition to check
      # @return [Boolean] true if condition is a grouping type
      def grouping_condition?(condition)
        GROUPING_CONDITIONS.include?(condition['condition'])
      end

      # Normalize a grouping condition (recursively normalize nested all/any arrays)
      # @param condition [Hash] Grouping condition to normalize
      # @return [Hash] Normalized grouping condition
      def normalize_grouping_condition(condition)
        result = { 'condition' => condition['condition'] }
        result['all'] = normalize_conditions_array(condition['all']) if condition['all'].present?
        result['any'] = normalize_conditions_array(condition['any']) if condition['any'].present?
        result
      end

      # Normalize a condition that has nested_fields
      # @param condition [Hash] Condition with nested_fields
      # @return [Hash] Normalized condition with nested_fields
      def normalize_condition_with_nested_fields(condition)
        result = condition.except('nested_fields')
        nested = condition['nested_fields']

        if nested.present?
          nested = nested.to_unsafe_h if nested.respond_to?(:to_unsafe_h)
          nested = nested.transform_keys(&:to_s)

          nf = {}
          nf['all'] = normalize_conditions_array(nested['all'] || []) if nested.key?('all')
          nf['any'] = normalize_conditions_array(nested['any'] || []) if nested.key?('any')
          result['nested_fields'] = nf
        end

        result
      end

      # Shared instance method for processing advanced query hash
      # Used by both BaseFilter and CustomJourneyRequestFilter to avoid duplication
      def process_advanced_query_hash(advanced_data_hash)
        normalized = normalize_advanced_hash(advanced_data_hash)
        self.advanced_query_hash = normalized
        self.query_hash = nil
        (normalized['all'] || []) + (normalized['any'] || [])
      end
    end
  end
end
