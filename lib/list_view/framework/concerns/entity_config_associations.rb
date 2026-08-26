# frozen_string_literal: true

module ListView
  module Framework
    module Concerns
      # Association-related configuration methods for EntityConfig
      # Extracted to reduce method count in main class
      module EntityConfigAssociations
        # User model field for storing starred filter IDs
        # @return [Symbol]
        def starred_filter_field
          :"starred_#{entity_type}_filters"
        end

        # User model field for storing UI preference (list/grid)
        # @return [Symbol]
        def ui_preference_field
          :"#{entity_type}_ui_preference"
        end

        # Association name for personalized column views
        # @return [Symbol]
        def personalised_columns_association
          :"#{entity_type}_personalised_columns_view"
        end

        # Association name for custom filters
        # @return [Symbol]
        def filter_association
          :"custom_#{entity_type}_filters"
        end
      end
    end
  end
end
