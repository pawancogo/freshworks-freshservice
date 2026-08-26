# frozen_string_literal: true

module ListView
  module Framework
    module Concerns
      # Star/Unstar logic for filters
      module FiltersStarring
        extend ActiveSupport::Concern

        included do
          # Star a filter
          def star
            ids = current_user.send(starred_filter_field) || []

            # Normalize filter_id based on type (integer for custom, string for default)
            filter_id = normalize_filter_id(@item[:id])

            save_starred_filter(ids << filter_id) unless ids.include?(filter_id)

            @response_data = {
              starred_filter_field.to_sym => current_user.send(starred_filter_field)
            }
            render '/response'
          end

          # Unstar a filter
          def unstar
            ids = current_user.send(starred_filter_field) || []

            # Normalize filter_id based on type (integer for custom, string for default)
            filter_id = normalize_filter_id(@item[:id])

            if ids.include?(filter_id)
              ids.delete(filter_id)
              save_starred_filter(ids)
            end

            @response_data = {
              starred_filter_field.to_sym => current_user.send(starred_filter_field)
            }
            render '/response'
          end

          private

          # Normalize filter ID to match old API behavior:
          # - Custom filter IDs (numeric) → Integer (e.g., 1638)
          # - Default filter IDs (string) → String (e.g., 'all', 'completed')
          def normalize_filter_id(id)
            # Check if it's a default filter (string ID in config)
            return id.to_s if @entity_config.visible_default_filters.include?(id.to_s)

            # Custom filter - return as integer
            id.to_i
          end

          # Save starred filter IDs to user
          # Only save IDs that belong to valid filters (custom or default)
          # IMPORTANT: Matches old API behavior - custom IDs as integers, default IDs as strings
          def save_starred_filter(ids)
            # Get valid filter IDs
            # Custom filters: integers from DB
            valid_custom_ids = scoper.ids  # Keep as integers!
            # Default filters: strings from config
            valid_default_ids = @entity_config.visible_default_filters  # Keep as strings!
            valid_ids = valid_custom_ids + valid_default_ids

            # Only keep IDs that are valid
            filtered_ids = ids & valid_ids

            current_user.send("#{starred_filter_field}=", filtered_ids)
            current_user.save(validate: false)
          end
        end
      end
    end
  end
end
