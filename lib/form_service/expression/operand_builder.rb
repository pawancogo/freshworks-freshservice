# frozen_string_literal: true

module FormService
  module Expression
    class OperandBuilder
      # Builds operand values hash from attributes and source object
      # Operand keys are without account_id suffix (e.g., 'cf_quantity' not 'cf_quantity_1')
      # Multi-select fields are converted to comma-separated display values
      # Note: Multi-select fields may not have 'cf_' prefix (e.g., 'multi_one_1')
      #
      # @param adapter [FormService::Formula::Adapters::BaseAdapter] Adapter for the source object
      # @param attributes [Hash] The field value attributes hash
      # @return [Hash] Hash of operand_name => value
      def self.call(adapter:, attributes:)
        new(adapter: adapter, attributes: attributes).call
      end

      def initialize(adapter:, attributes:)
        @adapter = adapter
        @attributes = attributes
      end

      def call
        build_operand_values_from_attributes(@adapter, @attributes)
      end

      private

      def build_operand_values_from_attributes(adapter, attributes)
        operand_values = adapter.default_operands_for_custom_validation.dup

        # Add custom field values from attributes (strip account_id suffix for operand key)
        attributes.each do |field_name, value|
          field_name_str = field_name.to_s

          # Strip account_id suffix: cf_quantity_1 -> cf_quantity, multi_one_1 -> multi_one
          operand_key = field_name_str.sub(/_#{adapter.account_id}$/, '')

          # Skip if already in operand_values (e.g., default operands like name, cost)
          next if operand_values.key?(operand_key)

          # Check if this is a valid field in the item
          field = adapter.find_field_by_name(field_name_str)
          next unless field

          operand_values[operand_key] = adapter.value_for_operand(field, value)
        end

        adapter.add_default_operands_for_custom_fields!(operand_values)
        operand_values
      end
    end
  end
end
