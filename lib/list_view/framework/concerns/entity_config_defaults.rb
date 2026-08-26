# frozen_string_literal: true

module ListView
  module Framework
    module Concerns
      # Default configuration values for EntityConfig
      # Extracted to reduce method count in main class
      module EntityConfigDefaults
        # Default number of results per page
        # @return [Integer]
        def default_per_page
          30
        end

        # Available per page options
        # @return [Array<Integer>]
        def per_page_options
          [10, 20, 30, 50, 100]
        end

        # Available view preferences
        # @return [Array<Symbol>]
        def view_preferences
          [:list, :grid]
        end

        # Default sort field
        # @return [Symbol]
        def default_sort_field
          :created_at
        end

        # Default sort order
        # @return [String] 'asc' or 'desc'
        def default_sort_order
          'desc'
        end

        # Sortable fields for this entity
        # @return [Array<Hash>] Array of {key:, label:} hashes
        def sort_fields
          [
            { key: :created_at, label: 'Created Date' },
            { key: :updated_at, label: 'Updated Date' }
          ]
        end

        # Labels for default filters
        # @return [Hash<Symbol, String>]
        def default_filter_labels
          {}
        end

        # Which default filters are visible
        # @return [Array<String>]
        def visible_default_filters
          default_filters.keys.map(&:to_s)
        end

        # Operators available for a specific field
        # @param field_name [String]
        # @return [Array<String>]
        def operators_for_field(field_name)
          %w[is is_in is_not is_not_in contains]
        end

        # Fields that need autocomplete (ID->Name lookup)
        # @return [Array<String>]
        def autocomplete_fields
          []
        end

        # Date fields for date range filtering
        # @return [Array<String>]
        def date_fields
          %w[created_at updated_at]
        end

        # Required privilege to view this entity
        # @return [Symbol, nil]
        def required_privilege
          nil
        end

        # Required feature flag
        # @return [Symbol, nil]
        def required_feature
          nil
        end

        # Default view preference
        # @return [Symbol]
        def default_view_preference
          :list
        end

        # Response root key for API responses
        # Override this in entity config for backward compatibility with FE
        # @return [String]
        # @example
        #   def response_root_key
        #     'journey_request_filter' # Old format
        #   end
        def response_root_key
          'filter' # Generic default
        end

        # Response attributes to include in filter API responses
        # Override this to customize which fields FE receives
        # @return [Array<Symbol>] List of attributes to include
        # @example Old journey_request format
        #   def response_attributes
        #     [:id, :name, :default, :query_hash, :user_id]
        #   end
        # @example New generic format
        #   def response_attributes
        #     [:id, :name, :default, :is_starred, :editable, :deletable,
        #      :query_hash, :order_by, :order_type, :per_page]
        #   end
        def response_attributes
          # New generic format with all fields
          [:id, :name, :default, :is_starred, :editable, :deletable,
           :query_hash, :order_by, :order_type, :per_page, :user_id,
           :created_at, :updated_at, :meta]
        end
      end
    end
  end
end
