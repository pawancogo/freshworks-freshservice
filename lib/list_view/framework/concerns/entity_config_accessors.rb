# frozen_string_literal: true

module ListView
  module Framework
    module Concerns
      # Provides accessor methods for configuration constants
      # Subclasses define constants (ENTITY_CONFIG, ASSOCIATIONS, etc.)
      # and get accessor methods automatically
      module EntityConfigAccessors
        extend ActiveSupport::Concern

        # ============================================
        # ENTITY_CONFIG Accessors
        # ============================================

        # @return [String]
        def entity_name
          self.class::ENTITY_CONFIG[:entity_name]
        end

        # @return [String]
        def model_class_name
          self.class::ENTITY_CONFIG[:model_class_name]
        end

        # @return [String]
        def base_route_path
          self.class::ENTITY_CONFIG[:base_route_path]
        end

        # @return [String]
        def response_root_key
          self.class::ENTITY_CONFIG[:response_root_key]
        end

        # @return [Array<Symbol>]
        def response_attributes
          self.class::ENTITY_CONFIG[:response_attributes]
        end

        # ============================================
        # ASSOCIATIONS Accessors
        # ============================================

        # @return [Symbol]
        def filter_association
          self.class::ASSOCIATIONS[:filter]
        end

        # @return [Symbol]
        def personalised_columns_association
          self.class::ASSOCIATIONS[:personalised_columns]
        end

        # @return [Symbol]
        def starred_filter_field
          self.class::ASSOCIATIONS[:starred_filter_field]
        end

        # @return [Symbol]
        def ui_preference_field
          self.class::ASSOCIATIONS[:ui_preference_field]
        end

        # ============================================
        # FIELDS Accessors
        # ============================================

        # @return [Array<String>]
        def filterable_fields
          self.class::FIELDS[:filterable]
        end

        # @return [Array<String>]
        def autocomplete_fields
          self.class::FIELDS[:autocomplete]
        end

        # @return [Array<String>]
        def date_fields
          self.class::FIELDS[:date]
        end

        # @return [Array<String>] Fields that can have nested_fields for custom field filtering
        def nested_field_parents
          self.class::FIELDS[:nested_field_parents] || []
        end

        # @return [Array<String>] Fields that should return raw IDs instead of enriched {id, value} objects
        # Default: All autocomplete fields return enriched objects
        # Exception: Fields listed here return raw IDs (e.g., owner_id in journey_request)
        def raw_id_fields
          self.class::FIELDS[:raw_id_fields] || []
        end

        # ============================================
        # SORTING Accessors
        # ============================================

        # @return [Symbol]
        def default_sort_field
          self.class::SORTING[:default_field]
        end

        # @return [String]
        def default_sort_order
          self.class::SORTING[:default_order]
        end

        # ============================================
        # VIEW_PREFS Accessors
        # ============================================

        # @return [Array<Symbol>]
        def view_preferences
          self.class::VIEW_PREFS[:options]
        end

        # @return [Symbol]
        def default_view_preference
          self.class::VIEW_PREFS[:default]
        end

        # ============================================
        # PERMISSIONS Accessors
        # ============================================

        # @return [Symbol]
        def required_privilege
          self.class::PERMISSIONS[:privilege]
        end

        # @return [Symbol]
        def required_feature
          self.class::PERMISSIONS[:feature]
        end

        # ============================================
        # PAGINATION Accessors
        # ============================================

        # @return [Integer]
        def default_per_page
          self.class::PAGINATION[:default_per_page]
        end

        # @return [Array<Integer>]
        def per_page_options
          self.class::PAGINATION[:options]
        end

        # ============================================
        # VISIBLE_DEFAULT_FILTERS Accessor
        # ============================================

        # @return [Array<String>]
        def visible_default_filters
          self.class::VISIBLE_DEFAULT_FILTERS
        end

        # ============================================
        # DEFAULT_FILTER_LABEL_KEYS Accessor
        # ============================================

        # @return [Hash<Symbol, String>]
        def default_filter_label_keys
          return {} unless self.class.const_defined?(:DEFAULT_FILTER_LABEL_KEYS)
          self.class::DEFAULT_FILTER_LABEL_KEYS
        end
      end
    end
  end
end
