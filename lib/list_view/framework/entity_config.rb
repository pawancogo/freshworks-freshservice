# frozen_string_literal: true

module ListView
  module Framework
    # Base class for entity-specific configuration
    # Subclasses define columns, filters, and behavior for specific entities
    # Follows Template Method pattern
    #
    # This is a truly generic framework that works for ANY module:
    # - Journeys (JourneyRequest, JourneyRequestActivity)
    # - Changes (Change)
    # - Problems (Problem)
    # - Assets (Asset)
    # - etc.
    #
    # Methods extracted to concerns to reduce complexity:
    # - EntityConfigAssociations: Association-related methods
    # - EntityConfigDefaults: Default value methods
    # - EntityConfigRoutes: Route configuration methods
    # - EntityConfigAccessors: Accessor methods for configuration constants
    class EntityConfig
      include ListView::Framework::Concerns::EntityConfigAssociations
      include ListView::Framework::Concerns::EntityConfigDefaults
      include ListView::Framework::Concerns::EntityConfigRoutes
      include ListView::Framework::Concerns::EntityConfigAccessors

      attr_reader :entity_type

      def initialize(entity_type)
        @entity_type = entity_type
      end

      # ============================================
      # ABSTRACT METHODS - Must be implemented by subclasses
      # ============================================
      # Note: entity_name, model_class_name, and filterable_fields are provided by
      # EntityConfigAccessors concern when subclasses define the appropriate constants
      # (ENTITY_CONFIG, FIELDS, etc.)

      # Default column configuration for list view
      # @return [Array<Hash>] Array of column definitions
      def default_columns
        raise NotImplementedError, "#{self.class} must implement #default_columns"
      end

      # Default filters (views) for this entity
      # @return [Hash<Symbol, Array>] Map of filter_key => query_hash
      def default_filters
        raise NotImplementedError, "#{self.class} must implement #default_filters"
      end

      # ============================================
      # HELPER METHODS
      # ============================================

      # Get label for a default filter
      # Supports both translation keys (via DEFAULT_FILTER_LABEL_KEYS constant)
      # and direct labels (via default_filter_labels method)
      # @param filter_key [Symbol]
      # @return [String]
      def label_for_filter(filter_key)
        # Check if default_filter_label_keys is defined (via constant)
        if respond_to?(:default_filter_label_keys) && default_filter_label_keys.present?
          translation_key = default_filter_label_keys[filter_key]
          return filter_key.to_s.humanize unless translation_key
          I18n.t(translation_key, default: filter_key.to_s.humanize)
        else
          # Fall back to default_filter_labels
          default_filter_labels[filter_key] || filter_key.to_s.titleize
        end
      end

      # Check if a field is filterable
      # @param field_name [String]
      # @return [Boolean]
      def filterable?(field_name)
        filterable_fields.include?(field_name.to_s)
      end

      # Check if a field is sortable
      # @param field_name [String]
      # @return [Boolean]
      def sortable?(field_name)
        sort_fields.any? { |sf| sf[:key].to_s == field_name.to_s }
      end

      # Extract module name from entity_type
      # @return [String] e.g., 'journeys', 'changes', 'problems'
      def module_name
        entity_type.to_s.split('.').first
      end

      # Extract simple entity name (without module prefix)
      # @return [String] e.g., 'journey_request', 'change', 'problem'
      def simple_entity_name
        parts = entity_type.to_s.split('.')
        (parts.length > 1) ? parts[1..-1].join('.') : parts.first
      end
    end
  end
end
