# frozen_string_literal: true

module FormService
  module Formula
    module Adapters
      # Base adapter interface for formula field computation
      # Implement this interface for each module that supports formula fields
      #
      # Example implementation:
      #   class CatalogItemAdapter < BaseAdapter
      #     def formula_fields
      #       source.flat_fields.select(&:formula_field?)
      #     end
      #   end
      #
      class BaseAdapter
        include FormService::Formula::ChoiceResolver

        attr_reader :source

        # @param source [Object] The source object (e.g., Catalog::Item, Task)
        def initialize(source)
          @source = source
        end

        # Returns formula fields from the source
        # @return [Array<Object>] Array of formula field objects
        def formula_fields
          raise NotImplementedError, "#{self.class} must implement #formula_fields"
        end

        def validation_fields
          raise NotImplementedError, "#{self.class} must implement #validation_fields"
        end

        # Checks if formula features are enabled for this module
        # @return [Boolean]
        def features_enabled?
          raise NotImplementedError, "#{self.class} must implement #features_enabled?"
        end

        def validation_enabled?
          raise NotImplementedError, "#{self.class} must implement #features_enabled?"
        end

        # Returns default operand values from the source (e.g., name, cost, category_name)
        # @return [Hash] Hash of operand_name => value
        def default_operands
          raise NotImplementedError, "#{self.class} must implement #default_operands"
        end

        def default_operands_for_custom_validation
          raise NotImplementedError, "#{self.class} must implement #default_operands"
        end

        # Finds a field by its name - override in subclass if needed
        # @param _field_name [String] The field name
        # @return [Object, nil] The field object or nil if not found
        def find_field_by_name(_field_name)
          raise NotImplementedError, "#{self.class} must implement #find_field_by_name"
        end

        # Normalizes a raw attribute value for use as an operand (e.g. date-only fields to Date;
        # number/decimal strings to Integer/Float in source-specific adapters).
        # Override in subclass to apply source-specific formatting.
        # @param _field [Object] The field object from find_field_by_name
        # @param value [Object] The raw value
        # @return [Object] The value to use in operand_values (default: unchanged)
        def value_for_operand(_field, value)
          value
        end

        # After merging request attributes, applies per-field-type defaults in +operand_values+ for fields
        # the client omitted from the request (e.g. unchecked checkboxes). No-op by default;
        # see CatalogItemAdapter.
        def add_default_operands_for_custom_fields!(_operand_values)
          nil
        end

        # Checks if the source has any formula fields
        # @return [Boolean]
        def formula_fields?
          formula_fields.any?
        end

        # Returns the account ID for stripping field name suffixes
        # @return [String]
        def account_id
          Account.current.id.to_s
        end

        # Service catalog maps dependent L2/L3 operands to cf_<api_name> (FS-377790). Tasks and other adapters
        # keep stripped request names as operand keys — they do not implement #nested_field? on field models.
        def supports_nested_fields?
          false
        end
      end
    end
  end
end
