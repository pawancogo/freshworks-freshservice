# frozen_string_literal: true

module Central
  module Sync
    module Models
      class Category < Base
        attr_reader :id

        FILTER_ATTRIBUTES = {
          between: {
            created_at: 'solution_categories',
            updated_at: 'solution_categories'
          },
          in: {
            id: 'solution_categories'
          }
        }.deep_freeze

        def initialize(args)
          super(args)
          @id = args[:id]
        end

        private

        def association
          :solution_categories
        end
      end
    end
  end
end
