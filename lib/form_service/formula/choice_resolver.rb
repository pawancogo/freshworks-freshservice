# frozen_string_literal: true

module FormService
  module Formula
    # Module for resolving field choice values to display names
    # Handles dropdowns (single/multi) and lookup fields (single/multi)
    #
    # Uses batch queries via ViewHandler.get_datasource_value for efficiency
    # Business object lookups use BoLookupHelper for Lego API integration
    #
    # Usage:
    #   include FormService::Formula::ChoiceResolver
    #
    #   resolve_multi_select_dropdown_values(field, ['uuid-1', 'uuid-2'])
    #   # => "Option A, Option B"
    #
    #   resolve_multi_lookup_values(field, [1, 2, 3])
    #   # => "John Doe, Jane Smith, Bob Wilson"
    #
    #   resolve_single_lookup_value(field, 42)
    #   # => "John Doe"
    #
    module ChoiceResolver
      extend ActiveSupport::Concern

      included do
        include LookupFields::BoLookupHelper
      end

      # ============================================
      # Public resolution methods
      # ============================================

      # Resolves multi-select dropdown choice IDs to comma-separated display values
      # Uses field.choices to map IDs to display values
      # @param field [Object] The multi-select dropdown field with choices
      # @param ids [Array] Array of selected choice IDs (can be UUIDs or integers)
      # @return [String] Comma-separated display values
      def resolve_multi_select_dropdown_values(field, ids)
        return '' if ids.blank?

        ids = normalize_choice_ids(ids)
        return '' if ids.empty?

        field.choices
             .filter_map { |choice| choice.value if ids.include?(choice.id.to_s) }
             .join(', ')
      rescue StandardError => e
        Rails.logger.error("[ChoiceResolver] Error resolving multi-select dropdown values: #{e.message}")
        ''
      end

      # Resolves multi-lookup field IDs to comma-separated display names
      # Uses batch query via ViewHandler for efficiency (1 query for all IDs)
      # @param field [Object] The multi-lookup field with data_source or bo_id
      # @param ids [Array] Array of selected IDs
      # @return [String] Comma-separated display names
      def resolve_multi_lookup_values(field, ids)
        return '' if ids.blank?

        ids = normalize_choice_ids(ids)
        return '' if ids.empty?

        resolve_lookup_ids_to_names(field, ids)
      rescue StandardError => e
        Rails.logger.error("[ChoiceResolver] Error resolving multi-lookup values: #{e.message}")
        ''
      end

      # Resolves single lookup field ID to display name
      # @param field [Object] The lookup field with data_source or bo_id
      # @param id [String, Integer] The selected ID
      # @return [String] Display name
      def resolve_single_lookup_value(field, id)
        return '' if id.blank?

        resolve_lookup_ids_to_names(field, [id.to_s])
      rescue StandardError => e
        Rails.logger.error("[ChoiceResolver] Error resolving single lookup value: #{e.message}")
        ''
      end

      # ============================================
      # Convenience method for field-based resolution
      # ============================================

      # Resolves any field value to its display string
      # Automatically detects field type and applies appropriate resolution
      # @param field [Object] The field object
      # @param value [Object] Raw value (single or array)
      # @return [String, Object] Resolved display value or original value
      def resolve_field_display_value(field, value)
        return value if field.blank?
        return '' if value.blank?

        if field.multi_select_dropdown?
          resolve_multi_select_dropdown_values(field, value)
        elsif field.multi_lookup_field?
          resolve_multi_lookup_values(field, value)
        elsif field.lookup_field?
          resolve_single_lookup_value(field, value)
        else
          value
        end
      end

      protected

      # Normalize IDs to array of strings
      # Handles integers, strings, UUIDs, and mixed arrays
      # @param ids [Array, String, Integer] IDs to normalize
      # @return [Array<String>] Normalized array of ID strings
      def normalize_choice_ids(ids)
        ids = ids.split(',') if ids.is_a?(String)
        Array(ids).compact.reject(&:blank?).map(&:to_s)
      end

      # Resolves lookup IDs to names using appropriate data source
      # Routes to business object or standard data source lookup
      # @param field [Object] The lookup field
      # @param ids [Array<String>] Array of ID strings
      # @return [String] Comma-separated display names
      def resolve_lookup_ids_to_names(field, ids)
        if field.bo_lookup?
          fetch_business_object_names(field.bo_id, ids)
        else
          fetch_datasource_names(field.data_source, ids)
        end
      end

      # Fetch names from Business Objects using Lego API
      # Uses bo_source_values from LookupFields::BoLookupHelper
      # @param bo_id [Integer] The business object type ID
      # @param ids [Array] Array of business object display IDs
      # @return [String] Comma-separated business object names
      def fetch_business_object_names(bo_id, ids)
        # bo_source_values returns [[id, name], [id, name], ...]
        values = bo_source_values(bo_id, ids)
        return '' if values.blank?

        # Extract names from the [id, name] pairs
        values.map { |_id, name| name }.join(', ')
      end

      # Fetch names from standard data sources (users, assets, locations, etc.)
      # Uses ViewHandler.get_datasource_value for batch efficiency (1 query for all IDs)
      # @param data_source [Integer] The data source ID (1=locations, 2=requesters, etc.)
      # @param ids [Array] Array of record IDs
      # @return [String] Comma-separated display values
      def fetch_datasource_names(data_source, ids)
        values = LookupFields::ViewHandler.get_datasource_value(data_source, ids)
        return '' if values.blank?

        values.map { |_id, name| name }.join(', ')
      end
    end
  end
end
