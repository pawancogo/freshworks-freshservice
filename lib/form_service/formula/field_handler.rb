# frozen_string_literal: true

module FormService
  module Formula
    # Service class for computing formula field values and merging them into attributes
    # Computes formulas using FieldComputer and maps results back to field names
    # The computed values are stored in the model's formulas JSON column
    #
    # Uses adapter pattern for module-specific logic (Catalog, Task, etc.)
    #
    # Usage:
    #   adapter = FormService::Formula::Adapters::CatalogItemAdapter.new(item)
    #   handler = FormService::Formula::FieldHandler.call(adapter: adapter, attributes: attributes)
    #   handler.retry_formula_sync_after_commit? #=> true/false
    #
    class FieldHandler
      attr_reader :adapter, :attributes, :retry_formula_sync_after_commit, :retry_after_seconds

      # @param adapter [FormService::Formula::Adapters::BaseAdapter] Adapter for the source object
      # @param attributes [Hash] The field value attributes hash
      def initialize(adapter:, attributes:)
        @adapter = adapter
        @attributes = attributes
        @retry_formula_sync_after_commit = false
        @retry_after_seconds = nil
      end

      def retry_formula_sync_after_commit?
        @retry_formula_sync_after_commit
      end

      # Class method for convenient calling
      # @param adapter [FormService::Formula::Adapters::BaseAdapter] Adapter for the source object
      # @param attributes [Hash] The field value attributes hash
      def self.call(adapter:, attributes:)
        handler = new(adapter: adapter, attributes: attributes)
        handler.call
        handler
      end

      # Computes formula field values and merges them into the attributes hash
      def call
        return unless adapter.features_enabled?
        return unless adapter.formula_fields?

        operand_values = build_operand_values_from_attributes
        formula_results = compute_and_map_results(operand_values)

        # Merge computed formula values into attributes
        # These will be stored in ext table's formulas JSON via set_field_values
        if formula_results.present?
          attributes.merge!(formula_results)
          Rails.logger.info("[FieldHandler] Formula values merged into attributes: #{formula_results}")
        end
      rescue => e
        Rails.logger.error("FieldHandler.call error: #{e.message}")
        Rails.logger.error(e.backtrace.join("\n"))
      end

      private

      # Builds operand values hash from attributes and source object
      # Operand keys are without account_id suffix (e.g., 'cf_quantity' not 'cf_quantity_1')
      # Multi-select fields are converted to comma-separated display values
      # Note: Multi-select fields may not have 'cf_' prefix (e.g., 'multi_one_1')
      def build_operand_values_from_attributes
        operand_values = adapter.default_operands.dup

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

          # For dependent fields issue of not having cd_ in name. (FS-377790) — catalog only; task fields
          # have no #nested_field? and use plain cf_* operand keys in expressions.
          operand_key = "cf_#{field.api_name}" if adapter.supports_nested_fields? && field.nested_field? && field_name_str.start_with?('cf_')

          # Convert multi-select values to comma-separated display values
          operand_values[operand_key] = extract_operand_value_for_field(field, value)
        end
        operand_values
      end

      # Extracts operand value, handling lookup and multi-select fields
      # Delegates to LookupResolver for field-based resolution
      # @param field [Object] The field object
      # @param value [Object] The raw value from attributes
      # @return [String, Object] Resolved display value or original value
      def extract_operand_value_for_field(field, value)
        adapter.resolve_field_display_value(field, value)
      end

      # Computes formulas using FieldComputer and maps results to field names
      def compute_and_map_results(operand_values)
        computer = FieldComputer.new(
          adapter: adapter,
          operand_values: operand_values
        )

        # compute_with_operands returns hash of column_name => value
        column_results = computer.compute_with_operands
        if computer.rate_limited?
          @retry_formula_sync_after_commit = true
          @retry_after_seconds = computer.retry_after_seconds
        end

        # Map column_name back to field.name for attributes
        map_results_to_field_names(column_results)
      end

      # Maps column_name keys to field.name keys for merging into attributes
      def map_results_to_field_names(column_results)
        return {} if column_results.blank?

        field_results = {}
        adapter.formula_fields.each do |field|
          next unless column_results.key?(field.column_name)

          field_results[field.name] = column_results[field.column_name]
        end

        field_results
      end
    end
  end
end
