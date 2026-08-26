# frozen_string_literal: true

module ListView
  module Framework
    module Concerns
      # Filter loading logic for ListView Framework
      # Handles retrieving default and custom filters
      module FiltersLoading
        extend ActiveSupport::Concern

        private

        # Load all filters (default + custom) for index action
        # Old API format: custom filters first (DESC), then default filters
        def load_filters
          custom_views = get_custom_views
          default_views = get_default_views

          editable_views = custom_views.select { |v| v[:user_id] == current_user.id }

          # Match old API: custom filters first (DESC), then default filters
          # Use pluralized root key from config (e.g., 'journey_request_filters')
          root_key = @entity_config.response_root_key.to_s.pluralize.to_sym
          @response_data = {
            root_key => custom_views + default_views,
            meta: { editable_filter_ids: editable_views.map { |f| f[:id] } }
          }
        end

        # Get custom filters from database
        # @return [Array<Hash>]
        # Matches old API format: minimal fields only (id, name, user_id, default)
        # Sorted by id DESC to match old API
        def get_custom_views
          allowed_attrs = @entity_config.response_attributes
          # NOTE: scoper already has account_id scope from association
          # Old API doesn't filter by workspace_id - journey_request filters are account-level
          # Sort by id DESC to match old API order
          filters = scoper.accessible_to_user(current_user).order(id: :desc)

          filters.filter_map do |filter|
            data = (filter.data || {}).with_indifferent_access
            is_advanced = data[:advanced_data_hash].present?

            attributes = {
              id: filter.id,
              name: filter.name,
              user_id: filter.user_id,
              default: false
            }

            # Add advanced attribute if configured
            attributes[:advanced] = is_advanced if allowed_attrs.include?(:advanced)

            # Filter to only include configured attributes
            attributes.select { |key, _value| allowed_attrs.include?(key) }
          end
        end

        # Get default filters from configuration
        # @return [Array<Hash>]
        # Matches old API format: minimal fields only (id, name, default)
        def get_default_views
          allowed_attrs = @entity_config.response_attributes

          @entity_config.visible_default_filters.filter_map do |filter_key|
            filter_sym = filter_key.to_sym
            next unless @entity_config.default_filters.key?(filter_sym)

            attributes = {
              id: filter_key.to_s,
              name: @entity_config.label_for_filter(filter_sym),
              default: true
            }

            # Filter to only include configured attributes
            attributes.select { |key, _value| allowed_attrs.include?(key) }
          end
        end

        # Load a single filter (default or custom)
        def load_object
          @item = params[:id].to_s.match?(/^\d+$/) ? load_custom_filter : fetch_default_filter(params[:id])
          log_and_render_404 unless @item
        end

        # Load custom filter from database
        def load_custom_filter
          # Integer ID = custom filter from DB
          # NOTE: scoper already has account_id scope from association
          # Old API: scoper.find_by(id: params[:id]) - no workspace_id filter!
          scoper.accessible_to_user(current_user)
                .where(id: params[:id])
                .first
        end

        # Fetch a default filter from configuration
        # @param filter_key [String]
        # @return [Hash, nil]
        def fetch_default_filter(filter_key)
          filter_sym = filter_key.to_sym
          return nil unless @entity_config.default_filters.key?(filter_sym)

          starred_ids = current_user.send(starred_filter_field) || []

          {
            id: filter_key,
            name: @entity_config.label_for_filter(filter_sym),
            default: true,
            is_starred: starred_ids.include?(filter_key.to_s),
            editable: false,
            deletable: false,
            query_hash: @entity_config.default_filters[filter_sym],
            order_by: @entity_config.default_sort_field.to_s,
            order_type: @entity_config.default_sort_order,
            per_page: @entity_config.default_per_page
          }
        end
      end
    end
  end
end
