# frozen_string_literal: true

module ListView
  module Framework
    module Concerns
      # Filter transformation logic for ListView Framework
      # Handles transforming filters for API responses
      module FiltersTransformation
        extend ActiveSupport::Concern

        private

        # Load response data for show/create/update actions
        # NOTE: SHOW/CREATE/UPDATE return FULL filter data (not filtered)
        # Only LIST endpoint filters to minimal fields
        def load_response_data
          attributes = @item.is_a?(Hash) ? transform_default_filter(@item) : transform_custom_filter(@item)

          # Use configured response root key (e.g., 'journey_request_filter' for old format)
          root_key = @entity_config.response_root_key.to_sym
          @response_data = { root_key => attributes }
        end

        # Transform default filter for API response
        # @param item [Hash]
        # @return [Hash]
        def transform_default_filter(item)
          starred_ids = current_user.send(starred_filter_field) || []

          result = item.merge(
            user_id: current_user.id,
            is_starred: starred_ids.include?(item[:id].to_s)
          )

          # Transform query_hash or advanced_query_hash
          apply_query_hash_transformation(result, item[:query_hash], item[:advanced_query_hash])

          result
        end

        # Transform custom filter for API response
        # @param filter [BaseFilter]
        # @return [Hash]
        def transform_custom_filter(filter)
          starred_ids = current_user.send(starred_filter_field) || []
          extracted = extract_filter_data(filter)

          build_custom_filter_response(filter, extracted, starred_ids)
        end

        # Transform query hash for API response
        # Uses generic transformer for date ranges, autocomplete fields, etc.
        # @param query_hash [Array<Hash>]
        # @return [Array<Hash>]
        def transform_query_hash(query_hash)
          transform_query_hash_or_advanced(query_hash, advanced: false)
        end

        # Transform advanced query hash for API response
        # @param advanced_query_hash [Hash]
        # @return [Hash]
        def transform_advanced_query_hash(advanced_query_hash)
          return nil unless advanced_query_hash

          transform_query_hash_or_advanced(advanced_query_hash, advanced: true)
        end

        # Common transformation logic for both basic and advanced query hashes
        # @param query_hash [Array<Hash>, Hash] Query hash to transform
        # @param advanced [Boolean] Whether this is an advanced filter
        # @return [Array<Hash>, Hash] Transformed query hash
        def transform_query_hash_or_advanced(query_hash, advanced: false)
          return (advanced ? nil : []) unless query_hash

          transformer = ListView::Framework::QueryHashTransformer.new(
            query_hash,
            @entity_config,
            current_context,
            advanced
          )

          result = transformer.to_json

          # Store meta if present (for autocomplete fields)
          @meta = result[:meta] if result[:meta].present?

          result[:query_hash]
        rescue StandardError => e
          error_type = advanced ? 'Advanced' : 'Query'
          Rails.logger.error "[ListView] #{error_type} hash transformation failed: #{e.message}"
          raise
        end

        # Filter response attributes based on entity configuration
        # Only includes attributes specified in entity config
        # @param attributes [Hash] All available attributes
        # @return [Hash] Filtered attributes
        def filter_response_attributes(attributes)
          allowed_attrs = @entity_config.response_attributes
          attributes.select { |key, _value| allowed_attrs.include?(key) }
        end

        # Extract data from filter (handles both new and old filter formats)
        def extract_filter_data(filter)
          if filter.respond_to?(:extract_data)
            filter.extract_data
          else
            extract_legacy_filter_data(filter)
          end
        end

        # Extract data from legacy filter format
        def extract_legacy_filter_data(filter)
          data = (filter.data || {}).with_indifferent_access
          {
            id: filter.id,
            name: filter.name,
            query_hash: data[:data_hash] || [],
            advanced_query_hash: data[:advanced_data_hash],
            order_by: legacy_order_by(data, filter),
            order_type: legacy_order_type(data, filter),
            per_page: legacy_per_page(data, filter),
            user_id: filter.user_id,
            created_at: filter.created_at,
            updated_at: filter.updated_at
          }
        end

        # Get order_by from legacy filter data
        def legacy_order_by(data, filter)
          data[:wf_order] || filter.order || 'id'
        end

        # Get order_type from legacy filter data
        def legacy_order_type(data, filter)
          data[:wf_order_type] || filter.order_type || 'desc'
        end

        # Get per_page from legacy filter data
        def legacy_per_page(data, filter)
          data[:wf_per_page] || filter.per_page || 30
        end

        # Build custom filter response hash
        def build_custom_filter_response(filter, extracted, starred_ids)
          result = {
            id: filter.id,
            name: extracted[:name],
            default: false,
            user_id: filter.user_id,
            visibility: filter.accessible&.visibility,
            is_starred: starred_ids.include?(filter.id) || starred_ids.include?(filter.id.to_s),
            editable: filter.user_id == current_user.id,
            deletable: filter.user_id == current_user.id,
            order_by: extracted[:order_by],
            order_type: extracted[:order_type],
            per_page: extracted[:per_page],
            created_at: filter.created_at,
            updated_at: filter.updated_at
          }

          # Transform query_hash or advanced_query_hash
          apply_query_hash_transformation(result, extracted[:query_hash], extracted[:advanced_query_hash])

          # Add meta if present (from transformation)
          result[:meta] = @meta if @meta.present?

          result
        end

        # Apply query hash transformation to result hash (common logic for default and custom filters)
        # @param result [Hash] Result hash to modify
        # @param query_hash [Array<Hash>, nil] Basic query hash
        # @param advanced_query_hash [Hash, nil] Advanced query hash
        def apply_query_hash_transformation(result, query_hash, advanced_query_hash)
          if advanced_query_hash.present?
            result[:advanced_query_hash] = transform_advanced_query_hash(advanced_query_hash)
            result[:query_hash] = nil
            result[:advanced] = true
          else
            result[:query_hash] = transform_query_hash(query_hash)
            result[:advanced_query_hash] = nil
            result[:advanced] = false
          end
        end
      end
    end
  end
end
