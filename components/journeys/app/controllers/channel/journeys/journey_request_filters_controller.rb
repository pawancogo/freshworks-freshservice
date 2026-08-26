# frozen_string_literal: true
module Channel
  module Journeys
    class JourneyRequestFiltersController < ::Journeys::JourneyRequestFiltersController
      include ::Channel::Internal::InternalServicesConcern

      # Skip v1 access check for channel API - internal services should work
      # regardless of esm_jr_contextual_fields flag state
      skip_before_action :check_v1_access

      private

      # ============================================
      # REMOVE THESE OVERRIDES WHEN V2 IS THE ONLY CONTROLLER
      # ============================================
      # These methods override v1 controller behavior to include advanced_query_hash
      # in channel API responses. When ERM flag (esm_jr_contextual_fields) is cleaned up
      # and v2 controller becomes the standard, this channel controller should:
      #   1. Inherit from ListView::Controllers::JourneyRequestFiltersController (v2) instead
      #   2. Remove all these override methods - v2 natively supports advanced filters
      #   3. Remove skip_before_action :check_v1_access
      #
      # Current overrides needed because v1 controller hardcodes stripping of advanced_query_hash
      # (not ERM-gated), so channel API needs to override to pass through all data.
      # ============================================

      # Channel API returns ALL filter data (including advanced_query_hash if present)
      # Let the consuming microservice decide what to use based on ERM flag
      def required_attributes
        attributes = blueprint.render_as_hash(@item, view: (@item.is_a?(filter_class) ? :public_api : :default_filter_view)).with_indifferent_access

        return attributes if spam_or_deleted_filter?

        # Always include advanced_query_hash if present (let microservice handle ERM logic)
        if @item.is_a?(filter_class)
          data = (@item.data || {}).with_indifferent_access
          if data[:advanced_data_hash].present?
            attributes[:advanced_query_hash] = transform_advanced_query_hash(data[:advanced_data_hash])
            attributes[:advanced] = true
          else
            attributes[:advanced] = false
          end
        end

        attributes
      end

      # Channel API transforms response but includes all fields
      # Microservice decides which query_hash to use.
      # advanced_query_hash is already transformed in required_attributes (no second pass).
      def transform_single_response(item)
        return item unless item[:query_hash] || item[:advanced_query_hash]

        apply_query_hash_transform!(item)
        item[:user_id] ||= current_user.id
        item
      end

      def apply_query_hash_transform!(item)
        return if item[:query_hash].blank?

        result = transform_with_query_hash_transformer(item[:query_hash], advanced: false, include_meta: true)
        item[:query_hash] = result[:query_hash]
        item[:meta] = result[:meta] if result[:meta].present?
      end

      # Channel API returns ALL filters (including those with advanced_data_hash)
      def get_custom_request_views
        scoper.my_journey_request_filters(current_user, :journey_request, current_account).each_with_object([]) do |filter, accessible_filters|
          unless current_user.business_agent? && !current_user.system_user?
            data = (filter.data || {}).with_indifferent_access

            accessible_filters << {
              id: filter.id,
              name: filter.name,
              user_id: filter.user_id,
              default: false,
              advanced: data[:advanced_data_hash].present?
            }
          end
        end
      end

      def transform_advanced_query_hash(advanced_data_hash)
        return nil unless advanced_data_hash

        transform_with_query_hash_transformer(advanced_data_hash, advanced: true)
      end

      def transform_with_query_hash_transformer(query_hash, advanced:, include_meta: false)
        transformer = ListView::Framework::QueryHashTransformer.new(
          query_hash,
          journey_request_entity_config,
          current_context,
          advanced
        )
        result = transformer.to_json
        include_meta ? result : result[:query_hash]
      end

      def journey_request_entity_config
        @journey_request_entity_config ||= ListView::Framework::EntityRegistry.get_config('journeys.journey_request')
      end
    end
  end
end
