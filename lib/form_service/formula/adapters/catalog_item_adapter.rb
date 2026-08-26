# frozen_string_literal: true

module FormService
  module Formula
    module Adapters
      # Adapter for Catalog::Item formula field computation
      # Implements BaseAdapter interface for Service Catalog items
      #
      # Usage:
      #   adapter = CatalogItemAdapter.new(catalog_item)
      #   FieldHandler.call(adapter: adapter, attributes: attributes)
      #
      class CatalogItemAdapter < BaseAdapter
        # Operand value when a field is absent from the request (OperandBuilder never merged a key).
        # Add entries here as more field types need a default for validation/expression operands.
        OPERAND_DEFAULT_BY_FIELD_TYPE = {
          custom_checkbox: false
        }.freeze

        # Returns formula fields from the catalog item
        # @return [Array<Catalog::ItemFormField>] Array of formula field objects
        def formula_fields
          @formula_fields ||= source.flat_fields.select(&:formula_field?)
        end

        # Returns fields with validation_constraint from the catalog item
        # @return [Array<Catalog::ItemFormField>] Array of validation field objects
        def validation_fields
          @validation_fields ||= source.validation_fields
        end

        # Checks if any validation fields exist
        # @return [Boolean]
        delegate :validation_fields?, to: :source

        # Checks if formula features are enabled for Service Catalog
        # @return [Boolean]
        def features_enabled?
          Account.current.features_included?(:formula_attachment_fields) && Account.current.itsm_sr_new_fields? && Account.current.support_v2?
        end

        def validation_enabled?
          Account.current.service_catalog_custom_validation?
        end

        # Returns default operand values from the catalog item
        # Default operands: name, cost, category_name (from Catalog::ItemConstants)
        # @return [Hash] Hash of operand_name => value
        def default_operands
          Catalog::ItemConstants::DEFAULT_FORMULA_FIELD_OPERANDS.index_with do |field_name|
            source.safe_send(field_name)
          end
        end

        def default_operands_for_custom_validation
          Catalog::ItemConstants::DEFAULT_FIELD_OPERANDS_FOR_CUSTOM_VALIDATION.index_with do |field_name|
            source.safe_send(field_name)
          end
        end

        # Finds a field by its name (with account_id suffix)
        # @param field_name [String] The field name (e.g., 'cf_multi_select_1')
        # @return [Catalog::ItemFormField, nil] The field object or nil if not found
        def find_field_by_name(field_name)
          flat_fields_by_name[field_name.to_s]
        end

        def supports_nested_fields?
          true
        end

        # Normalizes attribute values for operands: date-only datetime fields to Date; string values for
        # number fields to Integer; string values for decimal fields to Float (via BigDecimal); BigDecimal
        # operands to Float; other non-string numerics are left unchanged.
        # Date-only uses service_field_type :custom_date_time with field_options date_only (see #is_date_only?).
        # @param field [Catalog::ItemFormField] The field object
        # @param value [Object] The raw value
        # @return [Object] The value for operand (e.g. Date, Integer, Float, or unchanged)
        def value_for_operand(field, value)
          return value if value.blank?

          case field.field_type.to_sym
          when :custom_date
            format_value_as_date(field, value)
          when :custom_number
            format_value_as_integer(value)
          when :custom_decimal
            format_value_as_decimal(value)
          else
            value
          end
        end

        # See {OPERAND_DEFAULT_BY_FIELD_TYPE}. Override in a subclass if defaults need to be dynamic.
        def add_default_operands_for_custom_fields!(operand_values)
          source.flat_fields.each do |field|
            field_type = field.field_type.to_sym
            next if field.deleted || field.archived? || !OPERAND_DEFAULT_BY_FIELD_TYPE.key?(field_type)

            operand_key = operand_key_for(field.name)
            # Fill defaults only when no value was supplied: key absent, or key present with nil (same as
            # missing for plain Hash). Skip when a non-nil value exists (including false).
            next if operand_values.key?(operand_key) && !operand_values[operand_key].nil?

            operand_values[operand_key] = OPERAND_DEFAULT_BY_FIELD_TYPE[field_type] if default_operand_applicable?(field, operand_values)
          end
        end

        private

        # Operand keys match request attribute keys with the account id suffix removed (see OperandBuilder).
        def operand_key_for(field_name)
          field_name.to_s.sub(/_#{account_id}$/, '')
        end

        # If the request omitted this field, should we apply the default from OPERAND_DEFAULT_BY_FIELD_TYPE?
        # Checkboxes under a dynamic section only get a default when the parent’s selected choice shows that field.
        # Add more type checks (and OPERAND_DEFAULT_BY_FIELD_TYPE entries) when other types need rules.
        def default_operand_applicable?(field, operand_values)
          return unless field.field_type.to_sym == :custom_checkbox

          parent_field = field.parent_field
          return true if parent_field.blank?

          parent_field_operand_key = operand_key_for(parent_field.name)
          parent_choice_value = operand_values[parent_field_operand_key]
          return false if parent_choice_value.blank?

          parent_field.section_for(parent_choice_value).any? { |f| f.id == field.id }
        end

        # Only +String+ inputs are cast (base 10). Other types are returned unchanged for operand evaluation.
        def format_value_as_integer(value)
          return value unless value.is_a?(String) && value.respond_to?(:strip)

          Integer(value.strip, 10)
        rescue ArgumentError, TypeError
          value
        end

        # Rails encodes BigDecimal as JSON strings instead of JSON numbers, which leads to invalid operand
        # errors when Formserv evaluates those values.
        # Hence, convert BigDecimal to Float so decimals serialize as JSON numbers.
        def format_value_as_decimal(value)
          return BigDecimal(value.strip).to_f if value.is_a?(String) && value.respond_to?(:strip)

          value.to_f
        rescue ArgumentError, TypeError
          value
        end

        def format_value_as_date(field, value)
          return value unless field.is_date_only?

          case value
          when Time, DateTime, ActiveSupport::TimeWithZone
            value.to_date
          when Date
            value
          when String
            Date.parse(value)
          else
            value
          end
        rescue ArgumentError
          value
        end

        # Memoized hash of fields by name for O(1) lookup
        def flat_fields_by_name
          @flat_fields_by_name ||= source.flat_fields.index_by(&:name)
        end
      end
    end
  end
end
